--[[
    BLOX FRUITS - KAITUN EDITION (LV 1 - 2800) | BẢN ĐÃ FIX + AUTO CHUYỂN SEA
    THÊM MỚI:
    - Lv >= 700 (Sea 1): lấy Key ở Military Detective -> mở cửa Ice Admiral -> giết -> TravelDressrosa (Sea 2)
    - Lv >= 1500 (Sea 2): thử TravelZou, đánh Don Swan nếu đang có, bắt đầu nhiệm vụ rip_indra -> TravelZou (Sea 3)
    - Có dòng trạng thái dưới chữ KAITUN để biết script đang làm gì
    - Muốn script tự chạy lại sau khi đổi Sea: bỏ vào thư mục autoexec của executor,
      hoặc điền Config.AutoExecSource (queue_on_teleport)
    FIX CHÍNH:
    - [FIX] Tự ăn trái ác quỷ:
        1) EquipWeapon cũ cầm "bất kỳ Tool nào" trong Backpack (kể cả trái) -> giờ chỉ cầm Melee, bỏ qua mọi Fruit
        2) Auto-click dialogue cũ bấm nhầm nút "Yes/OK/Eat" của popup ăn trái -> giờ chặn toàn bộ UI có chữ Eat/Fruit/Store/Buy/Sell...
        3) Thêm FruitGuard: trái nào lỡ nằm trên tay sẽ tự trả về Backpack ngay
    - [FIX] Đếm kill bị gấp đôi (UI + đếm tay) -> ưu tiên số từ UI nhiệm vụ
    - [FIX] Loop ẩn UI + loop auto-click tranh nhau -> gộp thành 1 loop (click xong mới ẩn)
    - [FIX] Trái rớt không nhặt được làm kẹt tween vô hạn -> thêm blacklist theo số lần thử
    - [FIX] Mua võ: chỉ mua ở Sea 1, thất bại 3 lần thì nghỉ 3 phút (không bay lòng vòng)
    - [FIX] Anti-lag không còn làm trong suốt Handle của trái
    - [FIX] Vòng farm bọc pcall -> lỗi 1 lần không làm chết cả script
    - [FIX] Haki/Ken/Race ability có throttle, không spam remote
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer

--// ==========================================
--// CONFIG
--// ==========================================
local Config = {
    Enabled = true,
    SuperAntiLag = true,
    AutoSelectPirates = true,
    AutoFruitSniper = true,
    AutoBuyFightingStyles = true,
    AutoAnswerDialogue = true,
    TweenSpeed = 160,
    FarmOffset = CFrame.new(0, 12, 0),
    WeaponType = "Melee",

    -- Bảo vệ trái ác quỷ (không bao giờ cầm / ăn)
    FruitGuard = true,

    -- BLOCK UI
    BlockQuestUI = true,
    BlockDialogueUI = true,
    ForceHideMainQuest = true,

    -- Gom quái gần
    BringMobs = true,
    BringRadius = 150,
    MaxBringCount = 2,

    -- Fast Attack
    UltraFastAttack = true,
    AttackInterval = 0.045,
    BurstHitsPerTick = 2,
    AttackRange = 65,

    -- Stat: 75% Melee / 25% Defense
    AutoStats = true,
    StatMax = 2800,
    MeleeRatio = 0.75,

    AutoBusoHaki = true,
    AutoObservation = true,
    AutoRaceAbility = true,

    MaxTargetTime = 30, -- giây tối đa đánh 1 con (tránh kẹt)

    -- Tự chuyển Sea
    AutoSeaTravel = true,
    Sea2Level = 700,
    Sea3Level = 1500,
    Sea2RetryDelay = 240,  -- giây nghỉ giữa các lần thử Sea 2 nếu chưa thành công
    Sea3RetryDelay = 480,  -- giây nghỉ giữa các lần thử Sea 3
    -- Dán code chạy lại script (vd: 'loadstring(game:HttpGet("URL"))()') nếu không dùng autoexec
    AutoExecSource = "",
}

--// ==========================================
--// REMOTES & EVENTS
--// ==========================================
local RemotesFolder = ReplicatedStorage:WaitForChild("Remotes", 15)
assert(RemotesFolder, "[Kaitun] Không tìm thấy ReplicatedStorage.Remotes")
local CommF_ = RemotesFolder:WaitForChild("CommF_", 15)
assert(CommF_, "[Kaitun] Không tìm thấy CommF_")
local CommE = RemotesFolder:FindFirstChild("CommE")
local QuestUpdateRemote = RemotesFolder:FindFirstChild("QuestUpdate")
local RequestStreamRemote = RemotesFolder:FindFirstChild("RequestStreamAroundAsync")

local EventsFolder = ReplicatedStorage:FindFirstChild("Events")
local ActivateRaceV4Event = EventsFolder and EventsFolder:FindFirstChild("ActivateRaceV4")
local IsObservationActiveFn = EventsFolder and EventsFolder:FindFirstChild("IsObservationActive")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules", 15)
local NetFolder = ModulesFolder and ModulesFolder:WaitForChild("Net", 15)
assert(NetFolder, "[Kaitun] Không tìm thấy Modules.Net")
local RegisterAttack = NetFolder:WaitForChild("RE/RegisterAttack", 15)
local RegisterHit = NetFolder:WaitForChild("RE/RegisterHit", 15)
assert(RegisterAttack and RegisterHit, "[Kaitun] Không tìm thấy RegisterAttack/RegisterHit")

--// ==========================================
--// STATE
--// ==========================================
local State = {
    AntiLagDone = false,
    HasQuest = false,
    QuestUISeen = false,
    QuestAcceptedAt = 0,
    UIProgressAt = 0,
    CurrentQuest = nil,
    Kills = 0,
    TargetKills = 5,
    CurrentTarget = nil,
    CachedTargetPart = nil,
    CachedHitTable = nil,
    LastEquipCheck = 0,
    LastStyleCheck = 0,
    LastDialogueClick = 0,
    ActiveTween = nil,
    CharParts = {},
    CountedDead = setmetatable({}, { __mode = "k" }),
    IgnoredFruits = setmetatable({}, { __mode = "k" }),
    FruitAttempts = setmetatable({}, { __mode = "k" }),
    IsLootingFruit = false,
    IsBuyingStyle = false,
    StyleAttempts = {},
    StyleBackoffUntil = 0,
    SeaBackoffUntil = 0,
    IsDoingSeaQuest = false,
    StatusLabel = nil,
    AutoExecQueued = false,
}

local function ResetTarget()
    State.CurrentTarget = nil
    State.CachedTargetPart = nil
    State.CachedHitTable = nil
end

--// ==========================================
--// HELPERS
--// ==========================================
local function GetCurrentSea()
    if game.PlaceId == 2753915549 then return 1 end
    if game.PlaceId == 4442272183 then return 2 end
    if game.PlaceId == 7449423635 then return 3 end
    local data = LocalPlayer:FindFirstChild("Data")
    local lvlObj = data and data:FindFirstChild("Level")
    local lvl = lvlObj and lvlObj.Value or 1
    if lvl >= 1500 then return 3 elseif lvl >= 700 then return 2 else return 1 end
end

local function IsFruitTool(item)
    if not item or not item:IsA("Tool") then return false end
    if item.ToolTip == "Blox Fruit" then return true end
    return string.find(item.Name, "Fruit", 1, true) ~= nil
end

--// Trả mọi trái đang cầm trên tay về Backpack (chống ăn nhầm)
local function UnequipHeldFruit()
    local char = LocalPlayer.Character
    local backpack = LocalPlayer:FindFirstChild("Backpack")
    if not char or not backpack then return false end
    local did = false
    for _, item in ipairs(char:GetChildren()) do
        if IsFruitTool(item) then
            pcall(function() item.Parent = backpack end)
            did = true
        end
    end
    return did
end

--// ==========================================
--// SUPER ANTI-LAG
--// ==========================================
local VFXClasses = {
    ParticleEmitter = true, Trail = true, Beam = true, Fire = true, Smoke = true,
    Sparkles = true, PointLight = true, SpotLight = true, SurfaceLight = true,
    Highlight = true, Explosion = true,
}

local function ApplyAntiLagToInstance(inst, enemiesFolder, npcsFolder)
    if not inst or not inst.Parent then return end

    local cls = inst.ClassName
    if VFXClasses[cls] then
        if cls == "Explosion" then inst.Visible = false else inst.Enabled = false end
        return
    end

    if cls == "Terrain" then return end
    if enemiesFolder and inst:IsDescendantOf(enemiesFolder) then return end
    if npcsFolder and inst:IsDescendantOf(npcsFolder) then return end
    if LocalPlayer.Character and inst:IsDescendantOf(LocalPlayer.Character) then return end
    -- FIX: không đụng vào Tool (trái ác quỷ rớt ngoài map là Tool, không phải Model)
    if inst:FindFirstAncestorOfClass("Tool") or inst:IsA("Tool") then return end

    local modelAncestor = inst:FindFirstAncestorOfClass("Model")
    if modelAncestor and Players:GetPlayerFromCharacter(modelAncestor) then return end
    if modelAncestor and string.find(modelAncestor.Name, "Fruit", 1, true) then return end

    if inst:IsA("BasePart") then
        inst.Transparency = 1
        inst.CastShadow = false
        inst.Material = Enum.Material.SmoothPlastic
        inst.Reflectance = 0
    elseif cls == "Decal" or cls == "Texture" then
        inst.Transparency = 1
    elseif cls == "SurfaceAppearance" then
        inst:Destroy()
    elseif cls == "SpecialMesh" then
        inst.TextureId = ""
    end
end

local function EnableSuperAntiLag()
    if not Config.SuperAntiLag then
        State.AntiLagDone = true
        return
    end

    pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)

    pcall(function()
        Lighting.GlobalShadows = false
        Lighting.FogEnd = 9e9
        Lighting.Brightness = 1
        for _, child in ipairs(Lighting:GetChildren()) do
            if child:IsA("PostEffect") then
                child.Enabled = false
            elseif child:IsA("Atmosphere") or child:IsA("Sky") or child:IsA("Clouds") then
                child:Destroy()
            end
        end
    end)

    local terrain = workspace:FindFirstChildOfClass("Terrain")
    if terrain then
        pcall(function()
            terrain.Decoration = false
            terrain.WaterWaveSize = 0
            terrain.WaterWaveSpeed = 0
            terrain.WaterReflectance = 0
            terrain.WaterTransparency = 0.2
        end)
    end

    task.spawn(function()
        local ok = pcall(function()
            local enemiesFolder = workspace:FindFirstChild("Enemies")
            local npcsFolder = workspace:FindFirstChild("NPCs")
            local descendants = workspace:GetDescendants()
            for i = 1, #descendants do
                pcall(ApplyAntiLagToInstance, descendants[i], enemiesFolder, npcsFolder)
                if i % 250 == 0 then task.wait() end
            end
        end)
        State.AntiLagDone = true -- luôn thoát chờ dù có lỗi
    end)

    local pending = {}
    workspace.DescendantAdded:Connect(function(inst)
        if Config.SuperAntiLag then table.insert(pending, inst) end
    end)

    task.spawn(function()
        while task.wait(0.15) do
            if #pending > 0 then
                local enemiesFolder = workspace:FindFirstChild("Enemies")
                local npcsFolder = workspace:FindFirstChild("NPCs")
                local count = math.min(#pending, 150)
                for _ = 1, count do
                    local inst = table.remove(pending, 1)
                    pcall(ApplyAntiLagToInstance, inst, enemiesFolder, npcsFolder)
                end
            end
        end
    end)
end

EnableSuperAntiLag()

--// ==========================================
--// QUEST TABLE (SEA 1 - SEA 3, LEVEL 2800)
--// ==========================================
local QuestTable = {
    -- SEA 1
    { Sea = 1, Min = 0,    Max = 9,    QuestName = "BanditQuest1",        QuestIndex = 1, MobName = "Bandit",                RequiredKills = 5, NPC = "Bandit Quest Giver",     QuestPos = Vector3.new(1059, 15, 1550),     SpawnPos = Vector3.new(1145, 17, 1634) },
    { Sea = 1, Min = 10,   Max = 14,   QuestName = "JungleQuest",         QuestIndex = 1, MobName = "Monkey",                RequiredKills = 6, NPC = "Adventurer",             QuestPos = Vector3.new(-1598, 36, 153),     SpawnPos = Vector3.new(-1448, 67, 11) },
    { Sea = 1, Min = 15,   Max = 29,   QuestName = "JungleQuest",         QuestIndex = 2, MobName = "Gorilla",               RequiredKills = 8, NPC = "Adventurer",             QuestPos = Vector3.new(-1598, 36, 153),     SpawnPos = Vector3.new(-1142, 40, -515) },
    { Sea = 1, Min = 30,   Max = 39,   QuestName = "BuggyQuest1",         QuestIndex = 1, MobName = "Pirate",                RequiredKills = 8, NPC = "Pirate Adventurer",      QuestPos = Vector3.new(-1141, 4, 3831),     SpawnPos = Vector3.new(-1103, 13, 3896) },
    { Sea = 1, Min = 40,   Max = 59,   QuestName = "BuggyQuest1",         QuestIndex = 2, MobName = "Brute",                 RequiredKills = 8, NPC = "Pirate Adventurer",      QuestPos = Vector3.new(-1141, 4, 3831),     SpawnPos = Vector3.new(-1140, 14, 4322) },
    { Sea = 1, Min = 60,   Max = 74,   QuestName = "DesertQuest",         QuestIndex = 1, MobName = "Desert Bandit",         RequiredKills = 8, NPC = "Desert Adventurer",      QuestPos = Vector3.new(894, 6, 4390),       SpawnPos = Vector3.new(932, 7, 4484) },
    { Sea = 1, Min = 75,   Max = 89,   QuestName = "DesertQuest",         QuestIndex = 2, MobName = "Desert Officer",        RequiredKills = 6, NPC = "Desert Adventurer",      QuestPos = Vector3.new(894, 6, 4390),       SpawnPos = Vector3.new(1572, 10, 4373) },
    { Sea = 1, Min = 90,   Max = 99,   QuestName = "SnowQuest",           QuestIndex = 1, MobName = "Snow Bandit",           RequiredKills = 7, NPC = "Villager",               QuestPos = Vector3.new(1389, 88, -1298),    SpawnPos = Vector3.new(1354, 87, -1393) },
    { Sea = 1, Min = 100,  Max = 119,  QuestName = "SnowQuest",           QuestIndex = 2, MobName = "Snowman",               RequiredKills = 8, NPC = "Villager",               QuestPos = Vector3.new(1389, 88, -1298),    SpawnPos = Vector3.new(1201, 144, -1550) },
    { Sea = 1, Min = 120,  Max = 149,  QuestName = "MarineQuest2",        QuestIndex = 1, MobName = "Chief Petty Officer",   RequiredKills = 8, NPC = "Marine Leader",          QuestPos = Vector3.new(-5039, 27, 4324),    SpawnPos = Vector3.new(-4881, 22, 4273) },
    { Sea = 1, Min = 150,  Max = 174,  QuestName = "SkyQuest",            QuestIndex = 1, MobName = "Sky Bandit",            RequiredKills = 7, NPC = "Sky Adventurer",         QuestPos = Vector3.new(-4839, 717, -2619),  SpawnPos = Vector3.new(-4953, 295, -2899) },
    { Sea = 1, Min = 175,  Max = 189,  QuestName = "SkyQuest",            QuestIndex = 2, MobName = "Dark Master",           RequiredKills = 8, NPC = "Sky Adventurer",         QuestPos = Vector3.new(-4839, 717, -2619),  SpawnPos = Vector3.new(-5259, 391, -2229) },
    { Sea = 1, Min = 190,  Max = 209,  QuestName = "PrisonerQuest",       QuestIndex = 1, MobName = "Prisoner",              RequiredKills = 8, NPC = "Jail Keeper",            QuestPos = Vector3.new(5308, 1, 475),       SpawnPos = Vector3.new(5098, 0, 474) },
    { Sea = 1, Min = 210,  Max = 219,  QuestName = "PrisonerQuest",       QuestIndex = 2, MobName = "Dangerous Prisoner",    RequiredKills = 8, NPC = "Jail Keeper",            QuestPos = Vector3.new(5308, 1, 475),       SpawnPos = Vector3.new(5654, 15, 866) },
    { Sea = 1, Min = 220,  Max = 229,  QuestName = "ImpelQuest",          QuestIndex = 1, MobName = "Warden",                RequiredKills = 1, NPC = "Head Jailer",            QuestPos = Vector3.new(4854, 5, 740),       SpawnPos = Vector3.new(5232, 5, 747) },
    { Sea = 1, Min = 230,  Max = 239,  QuestName = "ImpelQuest",          QuestIndex = 2, MobName = "Chief Warden",          RequiredKills = 1, NPC = "Head Jailer",            QuestPos = Vector3.new(4854, 5, 740),       SpawnPos = Vector3.new(5206, 5, 886) },
    { Sea = 1, Min = 240,  Max = 249,  QuestName = "ImpelQuest",          QuestIndex = 3, MobName = "Swan",                  RequiredKills = 1, NPC = "Head Jailer",            QuestPos = Vector3.new(4854, 5, 740),       SpawnPos = Vector3.new(5230, 5, 749) },
    { Sea = 1, Min = 250,  Max = 274,  QuestName = "ColosseumQuest",      QuestIndex = 1, MobName = "Toga Warrior",          RequiredKills = 7, NPC = "Colosseum Quest Giver",  QuestPos = Vector3.new(-1580, 7, -2986),    SpawnPos = Vector3.new(-1820, 51, -2740) },
    { Sea = 1, Min = 275,  Max = 299,  QuestName = "ColosseumQuest",      QuestIndex = 2, MobName = "Gladiator",             RequiredKills = 8, NPC = "Colosseum Quest Giver",  QuestPos = Vector3.new(-1580, 7, -2986),    SpawnPos = Vector3.new(-1292, 56, -3339) },
    { Sea = 1, Min = 300,  Max = 324,  QuestName = "MagmaQuest",          QuestIndex = 1, MobName = "Military Soldier",      RequiredKills = 7, NPC = "The Mayor",              QuestPos = Vector3.new(-5313, 12, 8515),    SpawnPos = Vector3.new(-5411, 11, 8454) },
    { Sea = 1, Min = 325,  Max = 374,  QuestName = "MagmaQuest",          QuestIndex = 2, MobName = "Military Spy",          RequiredKills = 8, NPC = "The Mayor",              QuestPos = Vector3.new(-5313, 12, 8515),    SpawnPos = Vector3.new(-5802, 86, 8828) },
    { Sea = 1, Min = 375,  Max = 399,  QuestName = "FishmanQuest",        QuestIndex = 1, MobName = "Fishman Warrior",       RequiredKills = 8, NPC = "King Neptune",           QuestPos = Vector3.new(61122, 18, 1569),    SpawnPos = Vector3.new(60878, 18, 1543) },
    { Sea = 1, Min = 400,  Max = 449,  QuestName = "FishmanQuest",        QuestIndex = 2, MobName = "Fishman Commando",      RequiredKills = 7, NPC = "King Neptune",           QuestPos = Vector3.new(61122, 18, 1569),    SpawnPos = Vector3.new(61922, 18, 1493) },
    { Sea = 1, Min = 450,  Max = 474,  QuestName = "SkyExp1Quest",        QuestIndex = 1, MobName = "God's Guard",           RequiredKills = 7, NPC = "Mole",                   QuestPos = Vector3.new(-4721, 843, -1949),  SpawnPos = Vector3.new(-4710, 845, -1927) },
    { Sea = 1, Min = 475,  Max = 524,  QuestName = "SkyExp1Quest",        QuestIndex = 2, MobName = "Shanda",                RequiredKills = 9, NPC = "Mole",                   QuestPos = Vector3.new(-7859, 5544, -381),  SpawnPos = Vector3.new(-7678, 5566, -497) },
    { Sea = 1, Min = 525,  Max = 549,  QuestName = "SkyExp2Quest",        QuestIndex = 1, MobName = "Royal Squad",           RequiredKills = 8, NPC = "Sky Quest Giver 2",      QuestPos = Vector3.new(-7906, 5634, -1411), SpawnPos = Vector3.new(-7624, 5658, -1467) },
    { Sea = 1, Min = 550,  Max = 624,  QuestName = "SkyExp2Quest",        QuestIndex = 2, MobName = "Royal Soldier",         RequiredKills = 8, NPC = "Sky Quest Giver 2",      QuestPos = Vector3.new(-7906, 5634, -1411), SpawnPos = Vector3.new(-7836, 5645, -1790) },
    { Sea = 1, Min = 625,  Max = 649,  QuestName = "FountainQuest",       QuestIndex = 1, MobName = "Galley Pirate",         RequiredKills = 8, NPC = "Freezeburg Quest Giver", QuestPos = Vector3.new(5259, 37, 4050),     SpawnPos = Vector3.new(5551, 78, 3930) },
    { Sea = 1, Min = 650,  Max = 699,  QuestName = "FountainQuest",       QuestIndex = 2, MobName = "Galley Captain",        RequiredKills = 9, NPC = "Freezeburg Quest Giver", QuestPos = Vector3.new(5259, 37, 4050),     SpawnPos = Vector3.new(5441, 42, 4950) },

    -- SEA 2
    { Sea = 2, Min = 700,  Max = 724,  QuestName = "Area1Quest",          QuestIndex = 1, MobName = "Raider",                RequiredKills = 8, NPC = "Area 1 Quest Giver",     QuestPos = Vector3.new(-429, 71, 1836),     SpawnPos = Vector3.new(-728, 52, 2345) },
    { Sea = 2, Min = 725,  Max = 774,  QuestName = "Area1Quest",          QuestIndex = 2, MobName = "Mercenary",             RequiredKills = 8, NPC = "Area 1 Quest Giver",     QuestPos = Vector3.new(-429, 71, 1836),     SpawnPos = Vector3.new(-1004, 80, 1497) },
    { Sea = 2, Min = 775,  Max = 799,  QuestName = "Area2Quest",          QuestIndex = 1, MobName = "Swan Pirate",           RequiredKills = 8, NPC = "Area 2 Quest Giver",     QuestPos = Vector3.new(638, 73, 918),       SpawnPos = Vector3.new(1068, 137, 1322) },
    { Sea = 2, Min = 800,  Max = 874,  QuestName = "Area2Quest",          QuestIndex = 2, MobName = "Factory Staff",         RequiredKills = 8, NPC = "Area 2 Quest Giver",     QuestPos = Vector3.new(638, 73, 918),       SpawnPos = Vector3.new(73, 81, -27) },
    { Sea = 2, Min = 875,  Max = 899,  QuestName = "MarineQuest3",        QuestIndex = 1, MobName = "Marine Lieutenant",     RequiredKills = 8, NPC = "Marine Quest Giver",     QuestPos = Vector3.new(-2440, 73, -3216),   SpawnPos = Vector3.new(-2821, 75, -3070) },
    { Sea = 2, Min = 900,  Max = 949,  QuestName = "MarineQuest3",        QuestIndex = 2, MobName = "Marine Captain",        RequiredKills = 9, NPC = "Marine Quest Giver",     QuestPos = Vector3.new(-2440, 73, -3216),   SpawnPos = Vector3.new(-1861, 80, -3254) },
    { Sea = 2, Min = 950,  Max = 974,  QuestName = "ZombieQuest",         QuestIndex = 1, MobName = "Zombie",                RequiredKills = 8, NPC = "Graveyard Quest Giver",  QuestPos = Vector3.new(-5497, 47, -795),    SpawnPos = Vector3.new(-5657, 78, -928) },
    { Sea = 2, Min = 975,  Max = 999,  QuestName = "ZombieQuest",         QuestIndex = 2, MobName = "Vampire",               RequiredKills = 8, NPC = "Graveyard Quest Giver",  QuestPos = Vector3.new(-5497, 47, -795),    SpawnPos = Vector3.new(-6037, 32, -1340) },
    { Sea = 2, Min = 1000, Max = 1049, QuestName = "SnowMountainQuest",   QuestIndex = 1, MobName = "Snow Trooper",          RequiredKills = 8, NPC = "Snow Mountain Quest Giver",QuestPos = Vector3.new(609, 401, -5372), SpawnPos = Vector3.new(549, 427, -5563) },
    { Sea = 2, Min = 1050, Max = 1099, QuestName = "SnowMountainQuest",   QuestIndex = 2, MobName = "Winter Warrior",        RequiredKills = 9, NPC = "Snow Mountain Quest Giver",QuestPos = Vector3.new(609, 401, -5372), SpawnPos = Vector3.new(1142, 475, -5199) },
    { Sea = 2, Min = 1100, Max = 1124, QuestName = "IceSideQuest",        QuestIndex = 1, MobName = "Lab Subordinate",       RequiredKills = 8, NPC = "Hot and Cold Quest Giver",QuestPos = Vector3.new(-6064, 15, -4902),SpawnPos = Vector3.new(-5707, 15, -4513) },
    { Sea = 2, Min = 1125, Max = 1174, QuestName = "IceSideQuest",        QuestIndex = 2, MobName = "Horned Warrior",        RequiredKills = 9, NPC = "Hot and Cold Quest Giver",QuestPos = Vector3.new(-6064, 15, -4902),SpawnPos = Vector3.new(-6341, 15, -5723) },
    { Sea = 2, Min = 1175, Max = 1199, QuestName = "FireSideQuest",       QuestIndex = 1, MobName = "Magma Ninja",           RequiredKills = 8, NPC = "Hot and Cold Quest Giver",QuestPos = Vector3.new(-5428, 15, -5299),SpawnPos = Vector3.new(-5449, 76, -5808) },
    { Sea = 2, Min = 1200, Max = 1249, QuestName = "FireSideQuest",       QuestIndex = 2, MobName = "Lava Pirate",           RequiredKills = 8, NPC = "Hot and Cold Quest Giver",QuestPos = Vector3.new(-5428, 15, -5299),SpawnPos = Vector3.new(-5213, 49, -4701) },
    { Sea = 2, Min = 1250, Max = 1274, QuestName = "ShipQuest1",          QuestIndex = 1, MobName = "Ship Deckhand",         RequiredKills = 8, NPC = "Rear Admiral",           QuestPos = Vector3.new(1037, 125, 32911),   SpawnPos = Vector3.new(1212, 150, 33059) },
    { Sea = 2, Min = 1275, Max = 1299, QuestName = "ShipQuest1",          QuestIndex = 2, MobName = "Ship Engineer",         RequiredKills = 8, NPC = "Rear Admiral",           QuestPos = Vector3.new(1037, 125, 32911),   SpawnPos = Vector3.new(919, 43, 32977) },
    { Sea = 2, Min = 1300, Max = 1324, QuestName = "ShipQuest2",          QuestIndex = 1, MobName = "Ship Steward",          RequiredKills = 8, NPC = "Rear Admiral",           QuestPos = Vector3.new(968, 125, 33244),    SpawnPos = Vector3.new(919, 129, 33436) },
    { Sea = 2, Min = 1325, Max = 1349, QuestName = "ShipQuest2",          QuestIndex = 2, MobName = "Ship Officer",          RequiredKills = 8, NPC = "Rear Admiral",           QuestPos = Vector3.new(968, 125, 33244),    SpawnPos = Vector3.new(1036, 181, 33315) },
    { Sea = 2, Min = 1350, Max = 1374, QuestName = "FrostQuest",          QuestIndex = 1, MobName = "Arctic Warrior",        RequiredKills = 8, NPC = "Frost Quest Giver",      QuestPos = Vector3.new(5667, 26, -6486),    SpawnPos = Vector3.new(5966, 62, -6179) },
    { Sea = 2, Min = 1375, Max = 1424, QuestName = "FrostQuest",          QuestIndex = 2, MobName = "Snow Lurker",           RequiredKills = 8, NPC = "Frost Quest Giver",      QuestPos = Vector3.new(5667, 26, -6486),    SpawnPos = Vector3.new(5407, 69, -6880) },
    { Sea = 2, Min = 1425, Max = 1449, QuestName = "ForgottenQuest",      QuestIndex = 1, MobName = "Sea Soldier",           RequiredKills = 8, NPC = "Forgotten Quest Giver",  QuestPos = Vector3.new(-3054, 235, -10142),SpawnPos = Vector3.new(-3028, 64, -9775) },
    { Sea = 2, Min = 1450, Max = 1499, QuestName = "ForgottenQuest",      QuestIndex = 2, MobName = "Water Fighter",         RequiredKills = 8, NPC = "Forgotten Quest Giver",  QuestPos = Vector3.new(-3054, 235, -10142),SpawnPos = Vector3.new(-3352, 285, -10534) },

    -- SEA 3 (TỚI LEVEL 2800)
    { Sea = 3, Min = 1500, Max = 1524, QuestName = "PiratePortQuest",     QuestIndex = 1, MobName = "Pirate Millionaire",    RequiredKills = 8, NPC = "Pirate Port Quest Giver",QuestPos = Vector3.new(-290, 42, 5581),    SpawnPos = Vector3.new(-245, 47, 5584) },
    { Sea = 3, Min = 1525, Max = 1574, QuestName = "PiratePortQuest",     QuestIndex = 2, MobName = "Pistol Billionaire",    RequiredKills = 8, NPC = "Pirate Port Quest Giver",QuestPos = Vector3.new(-290, 42, 5581),    SpawnPos = Vector3.new(-187, 86, 6013) },
    { Sea = 3, Min = 1575, Max = 1599, QuestName = "AmazonQuest",         QuestIndex = 1, MobName = "Dragon Crew Warrior",   RequiredKills = 8, NPC = "Hydra Town Quest Giver", QuestPos = Vector3.new(5832, 51, -1101),  SpawnPos = Vector3.new(6141, 51, -1340) },
    { Sea = 3, Min = 1600, Max = 1624, QuestName = "AmazonQuest",         QuestIndex = 2, MobName = "Dragon Crew Archer",    RequiredKills = 8, NPC = "Hydra Town Quest Giver", QuestPos = Vector3.new(5832, 51, -1101),  SpawnPos = Vector3.new(6616, 441, 446) },
    { Sea = 3, Min = 1625, Max = 1649, QuestName = "AmazonQuest2",        QuestIndex = 1, MobName = "Female Islander",       RequiredKills = 8, NPC = "Hydra Town Quest Giver", QuestPos = Vector3.new(5446, 601, 749),   SpawnPos = Vector3.new(4685, 778, 813) },
    { Sea = 3, Min = 1650, Max = 1699, QuestName = "AmazonQuest2",        QuestIndex = 2, MobName = "Giant Islander",        RequiredKills = 8, NPC = "Hydra Town Quest Giver", QuestPos = Vector3.new(5446, 601, 749),   SpawnPos = Vector3.new(4729, 590, -36) },
    { Sea = 3, Min = 1700, Max = 1724, QuestName = "MarineTreeIsland",    QuestIndex = 1, MobName = "Marine Commodore",      RequiredKills = 8, NPC = "Marine Tree Quest Giver",QuestPos = Vector3.new(2180, 26, -6741),  SpawnPos = Vector3.new(2286, 73, -7157) },
    { Sea = 3, Min = 1725, Max = 1774, QuestName = "MarineTreeIsland",    QuestIndex = 2, MobName = "Marine Rear Admiral",   RequiredKills = 8, NPC = "Marine Tree Quest Giver",QuestPos = Vector3.new(2180, 26, -6741),  SpawnPos = Vector3.new(3656, 160, -7001) },
    { Sea = 3, Min = 1775, Max = 1799, QuestName = "DeepForestIsland3",   QuestIndex = 1, MobName = "Fishman Raider",        RequiredKills = 8, NPC = "Turtle Adventure Quest Giver",QuestPos = Vector3.new(-13234, 332, -7625),SpawnPos = Vector3.new(-10407, 331, -8368) },
    { Sea = 3, Min = 1800, Max = 1824, QuestName = "DeepForestIsland3",   QuestIndex = 2, MobName = "Fishman Captain",       RequiredKills = 8, NPC = "Turtle Adventure Quest Giver",QuestPos = Vector3.new(-13234, 332, -7625),SpawnPos = Vector3.new(-10993, 332, -8940) },
    { Sea = 3, Min = 1825, Max = 1849, QuestName = "DeepForestIsland",    QuestIndex = 1, MobName = "Forest Pirate",         RequiredKills = 8, NPC = "Deep Forest Quest Giver",QuestPos = Vector3.new(-13234, 332, -7625),SpawnPos = Vector3.new(-13274, 332, -7769) },
    { Sea = 3, Min = 1850, Max = 1899, QuestName = "DeepForestIsland",    QuestIndex = 2, MobName = "Mythological Pirate",   RequiredKills = 8, NPC = "Deep Forest Quest Giver",QuestPos = Vector3.new(-13234, 332, -7625),SpawnPos = Vector3.new(-13680, 501, -6991) },
    { Sea = 3, Min = 1900, Max = 1924, QuestName = "DeepForestIsland2",   QuestIndex = 1, MobName = "Jungle Pirate",         RequiredKills = 8, NPC = "Deep Forest Quest Giver",QuestPos = Vector3.new(-12680, 388, -9902),SpawnPos = Vector3.new(-12256, 331, -10485) },
    { Sea = 3, Min = 1925, Max = 1974, QuestName = "DeepForestIsland2",   QuestIndex = 2, MobName = "Musketeer Pirate",      RequiredKills = 8, NPC = "Deep Forest Quest Giver",QuestPos = Vector3.new(-12680, 388, -9902),SpawnPos = Vector3.new(-13457, 391, -9859) },
    { Sea = 3, Min = 1975, Max = 1999, QuestName = "HauntedQuest1",       QuestIndex = 1, MobName = "Reborn Skeleton",       RequiredKills = 8, NPC = "Haunted Castle Quest Giver 1",QuestPos = Vector3.new(-9479, 141, 5566),SpawnPos = Vector3.new(-8763, 165, 6159) },
    { Sea = 3, Min = 2000, Max = 2024, QuestName = "HauntedQuest1",       QuestIndex = 2, MobName = "Living Zombie",         RequiredKills = 8, NPC = "Haunted Castle Quest Giver 1",QuestPos = Vector3.new(-9479, 141, 5566),SpawnPos = Vector3.new(-10144, 138, 5838) },
    { Sea = 3, Min = 2025, Max = 2049, QuestName = "HauntedQuest2",       QuestIndex = 1, MobName = "Demonic Soul",          RequiredKills = 8, NPC = "Haunted Castle Quest Giver 2",QuestPos = Vector3.new(-9516, 172, 6078),SpawnPos = Vector3.new(-9505, 172, 6158) },
    { Sea = 3, Min = 2050, Max = 2074, QuestName = "HauntedQuest2",       QuestIndex = 2, MobName = "Posessed Mummy",        RequiredKills = 8, NPC = "Haunted Castle Quest Giver 2",QuestPos = Vector3.new(-9516, 172, 6078),SpawnPos = Vector3.new(-9582, 6, 6205) },
    { Sea = 3, Min = 2075, Max = 2099, QuestName = "NutsIslandQuest",     QuestIndex = 1, MobName = "Peanut Scout",          RequiredKills = 8, NPC = "Peanut Quest Giver",     QuestPos = Vector3.new(-2104, 38, -10194), SpawnPos = Vector3.new(-2143, 47, -10029) },
    { Sea = 3, Min = 2100, Max = 2124, QuestName = "NutsIslandQuest",     QuestIndex = 2, MobName = "Peanut President",      RequiredKills = 8, NPC = "Peanut Quest Giver",     QuestPos = Vector3.new(-2104, 38, -10194), SpawnPos = Vector3.new(-1859, 38, -10422) },
    { Sea = 3, Min = 2125, Max = 2149, QuestName = "IceCreamIslandQuest", QuestIndex = 1, MobName = "Ice Cream Chef",        RequiredKills = 8, NPC = "Ice Cream Quest Giver",  QuestPos = Vector3.new(-820, 65, -10965),  SpawnPos = Vector3.new(-872, 65, -10919) },
    { Sea = 3, Min = 2150, Max = 2199, QuestName = "IceCreamIslandQuest", QuestIndex = 2, MobName = "Ice Cream Commander",   RequiredKills = 8, NPC = "Ice Cream Quest Giver",  QuestPos = Vector3.new(-820, 65, -10965),  SpawnPos = Vector3.new(-558, 112, -11288) },
    { Sea = 3, Min = 2200, Max = 2224, QuestName = "CakeQuest1",          QuestIndex = 1, MobName = "Cookie Crafter",        RequiredKills = 8, NPC = "Cake Quest Giver 1",     QuestPos = Vector3.new(-2021, 37, -12028), SpawnPos = Vector3.new(-2374, 37, -12125) },
    { Sea = 3, Min = 2225, Max = 2249, QuestName = "CakeQuest1",          QuestIndex = 2, MobName = "Cake Guard",            RequiredKills = 8, NPC = "Cake Quest Giver 1",     QuestPos = Vector3.new(-2021, 37, -12028), SpawnPos = Vector3.new(-1598, 43, -12244) },
    { Sea = 3, Min = 2250, Max = 2274, QuestName = "CakeQuest2",          QuestIndex = 1, MobName = "Baking Staff",          RequiredKills = 8, NPC = "Cake Quest Giver 2",     QuestPos = Vector3.new(-1927, 37, -12842), SpawnPos = Vector3.new(-1887, 77, -12998) },
    { Sea = 3, Min = 2275, Max = 2299, QuestName = "CakeQuest2",          QuestIndex = 2, MobName = "Head Baker",            RequiredKills = 8, NPC = "Cake Quest Giver 2",     QuestPos = Vector3.new(-1927, 37, -12842), SpawnPos = Vector3.new(-2216, 82, -12860) },
    { Sea = 3, Min = 2300, Max = 2324, QuestName = "ChocQuest1",          QuestIndex = 1, MobName = "Cocoa Warrior",         RequiredKills = 8, NPC = "Chocolate Quest Giver 1",QuestPos = Vector3.new(233, 29, -12201),  SpawnPos = Vector3.new(-21, 80, -12352) },
    { Sea = 3, Min = 2325, Max = 2349, QuestName = "ChocQuest1",          QuestIndex = 2, MobName = "Chocolate Bar Battler", RequiredKills = 8, NPC = "Chocolate Quest Giver 1",QuestPos = Vector3.new(233, 29, -12201),  SpawnPos = Vector3.new(582, 77, -12463) },
    { Sea = 3, Min = 2350, Max = 2374, QuestName = "ChocQuest2",          QuestIndex = 1, MobName = "Sweet Thief",           RequiredKills = 8, NPC = "Chocolate Quest Giver 2",QuestPos = Vector3.new(150, 30, -12774),  SpawnPos = Vector3.new(165, 76, -12600) },
    { Sea = 3, Min = 2375, Max = 2399, QuestName = "ChocQuest2",          QuestIndex = 2, MobName = "Candy Rebel",           RequiredKills = 8, NPC = "Chocolate Quest Giver 2",QuestPos = Vector3.new(150, 30, -12774),  SpawnPos = Vector3.new(134, 77, -12876) },
    { Sea = 3, Min = 2400, Max = 2424, QuestName = "CandyQuest1",         QuestIndex = 1, MobName = "Candy Pirate",          RequiredKills = 8, NPC = "Candy Cane Quest Giver", QuestPos = Vector3.new(-1150, 20, -14446),SpawnPos = Vector3.new(-1310, 20, -14500) },
    { Sea = 3, Min = 2425, Max = 2449, QuestName = "CandyQuest1",         QuestIndex = 2, MobName = "Snow Demon",            RequiredKills = 8, NPC = "Candy Cane Quest Giver", QuestPos = Vector3.new(-1150, 20, -14446),SpawnPos = Vector3.new(-880, 20, -14500) },
    { Sea = 3, Min = 2450, Max = 2474, QuestName = "TikiQuest1",          QuestIndex = 1, MobName = "Isle Outlaw",           RequiredKills = 8, NPC = "Tiki Quest Giver 1",     QuestPos = Vector3.new(-16547, 61, -173), SpawnPos = Vector3.new(-16442, 116, -264) },
    { Sea = 3, Min = 2475, Max = 2499, QuestName = "TikiQuest1",          QuestIndex = 2, MobName = "Island Boy",            RequiredKills = 8, NPC = "Tiki Quest Giver 1",     QuestPos = Vector3.new(-16547, 61, -173), SpawnPos = Vector3.new(-16901, 84, -192) },
    { Sea = 3, Min = 2500, Max = 2524, QuestName = "TikiQuest2",          QuestIndex = 1, MobName = "Sun-kissed Warrior",    RequiredKills = 8, NPC = "Tiki Quest Giver 2",     QuestPos = Vector3.new(-16539, 55, 1051), SpawnPos = Vector3.new(-16255, 55, 1080) },
    { Sea = 3, Min = 2525, Max = 2549, QuestName = "TikiQuest2",          QuestIndex = 2, MobName = "Isle Champion",         RequiredKills = 8, NPC = "Tiki Quest Giver 2",     QuestPos = Vector3.new(-16539, 55, 1051), SpawnPos = Vector3.new(-16641, 235, 1031) },
    { Sea = 3, Min = 2550, Max = 2574, QuestName = "TikiQuest3",          QuestIndex = 1, MobName = "Serpent Hunter",        RequiredKills = 8, NPC = "Tiki Quest Giver 3",     QuestPos = Vector3.new(-16665, 105, 1580),SpawnPos = Vector3.new(-16621, 121, 1291) },
    { Sea = 3, Min = 2575, Max = 2599, QuestName = "TikiQuest3",          QuestIndex = 2, MobName = "Skull Slayer",          RequiredKills = 8, NPC = "Tiki Quest Giver 3",     QuestPos = Vector3.new(-16665, 105, 1580),SpawnPos = Vector3.new(-16779, 232, 1442) },
    { Sea = 3, Min = 2600, Max = 2624, QuestName = "SubmergedQuest1",     QuestIndex = 1, MobName = "Reef Bandit",           RequiredKills = 8, NPC = "Submerged Quest Giver 1",QuestPos = Vector3.new(10779, -2088, 9265), SpawnPos = Vector3.new(11019, -2146, 9342) },
    { Sea = 3, Min = 2625, Max = 2649, QuestName = "SubmergedQuest1",     QuestIndex = 2, MobName = "Coral Pirate",          RequiredKills = 8, NPC = "Submerged Quest Giver 1",QuestPos = Vector3.new(10779, -2088, 9265), SpawnPos = Vector3.new(10809, -2030, 9364) },
    { Sea = 3, Min = 2650, Max = 2674, QuestName = "SubmergedQuest2",     QuestIndex = 1, MobName = "Sea Chanter",           RequiredKills = 8, NPC = "Submerged Quest Giver 2",QuestPos = Vector3.new(10882, -2086, 10034),SpawnPos = Vector3.new(10621, -2088, 10102) },
    { Sea = 3, Min = 2675, Max = 2699, QuestName = "SubmergedQuest2",     QuestIndex = 2, MobName = "Ocean Prophet",         RequiredKills = 8, NPC = "Submerged Quest Giver 2",QuestPos = Vector3.new(10882, -2086, 10034),SpawnPos = Vector3.new(11056, -2002, 10034) },
    { Sea = 3, Min = 2700, Max = 2724, QuestName = "SubmergedQuest3",     QuestIndex = 1, MobName = "High Disciple",         RequiredKills = 8, NPC = "Submerged Quest Giver 3",QuestPos = Vector3.new(9637, -1992, 9610),  SpawnPos = Vector3.new(9828, -1941, 9693) },
    { Sea = 3, Min = 2725, Max = 9999, QuestName = "SubmergedQuest3",     QuestIndex = 2, MobName = "Grand Devotee",         RequiredKills = 8, NPC = "Submerged Quest Giver 3",QuestPos = Vector3.new(9637, -1992, 9610),  SpawnPos = Vector3.new(9558, -1928, 9859) },
}

--// ==========================================
--// RAINBOW "KAITUN" CENTER OVERLAY
--// ==========================================
local function CreateKaitunText()
    local parent = CoreGui
    if gethui then
        local ok, ui = pcall(gethui)
        if ok and ui then parent = ui end
    end

    for _, name in ipairs({ "AxiomUltraHUD", "AxiomKaitunOverlay" }) do
        local old = parent:FindFirstChild(name)
        if old then old:Destroy() end
    end

    local Gui = Instance.new("ScreenGui")
    Gui.Name = "AxiomKaitunOverlay"
    Gui.IgnoreGuiInset = true
    Gui.ResetOnSpawn = false
    Gui.DisplayOrder = 999
    local okParent = pcall(function() Gui.Parent = parent end)
    if not okParent then Gui.Parent = LocalPlayer:WaitForChild("PlayerGui") end

    local Label = Instance.new("TextLabel")
    Label.Name = "KaitunText"
    Label.AnchorPoint = Vector2.new(0.5, 0.5)
    Label.Position = UDim2.fromScale(0.5, 0.5)
    Label.Size = UDim2.fromOffset(520, 120)
    Label.BackgroundTransparency = 1
    Label.Text = "KAITUN"
    Label.Font = Enum.Font.GothamBlack
    Label.TextSize = 72
    Label.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
    Label.TextStrokeTransparency = 0.25
    Label.Active = false
    Label.Selectable = false
    Label.Parent = Gui

    local StatusLabel = Instance.new("TextLabel")
    StatusLabel.Name = "KaitunStatus"
    StatusLabel.AnchorPoint = Vector2.new(0.5, 0.5)
    StatusLabel.Position = UDim2.new(0.5, 0, 0.5, 70)
    StatusLabel.Size = UDim2.fromOffset(760, 28)
    StatusLabel.BackgroundTransparency = 1
    StatusLabel.Text = "Đang khởi động..."
    StatusLabel.Font = Enum.Font.GothamBold
    StatusLabel.TextSize = 20
    StatusLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
    StatusLabel.TextStrokeTransparency = 0.3
    StatusLabel.Active = false
    StatusLabel.Selectable = false
    StatusLabel.Parent = Gui
    State.StatusLabel = StatusLabel

    RunService.RenderStepped:Connect(function()
        if Label.Parent then
            Label.TextColor3 = Color3.fromHSV((tick() * 0.35) % 1, 0.9, 1)
        end
    end)
end

pcall(CreateKaitunText)

local function SetStatus(txt)
    local lbl = State.StatusLabel
    if lbl and lbl.Parent then
        lbl.Text = txt
    end
end

--// ==========================================
--// TEXT MATCHING (CHẶN POPUP ĂN TRÁI / MUA / BÁN)
--// ==========================================
local function NormalizeText(txt)
    if type(txt) ~= "string" then return "" end
    txt = string.lower(txt)
    txt = string.gsub(txt, "<[^>]+>", "")
    txt = string.gsub(txt, "[%.!%?,]", "")
    return string.match(txt, "^%s*(.-)%s*$") or ""
end

local function HasWord(low, word)
    return string.find(low, "%f[%a]" .. word .. "%f[%A]") ~= nil
end

local BlockedAscii = { "eat", "eating", "fruit", "fruits", "devil", "store", "sell", "buy", "purchase", "refund" }
local BlockedViet = { "ăn trái", "ăn quả", "trái ác quỷ", "ác quỷ", "cất trữ" }

local function IsBlockedText(txt)
    local low = NormalizeText(txt)
    if low == "" then return false end
    for _, w in ipairs(BlockedAscii) do
        if HasWord(low, w) then return true end
    end
    for _, w in ipairs(BlockedViet) do
        if string.find(low, w, 1, true) then return true end
    end
    return false
end

local NegativeExact = {
    ["no"] = true, ["cancel"] = true, ["close"] = true, ["exit"] = true, ["leave"] = true,
    ["back"] = true, ["nevermind"] = true, ["never mind"] = true, ["decline"] = true, ["refuse"] = true,
    ["từ chối"] = true, ["hủy"] = true, ["đóng"] = true, ["thoát"] = true, ["không"] = true, ["quay lại"] = true,
}

local PositiveExact = {
    ["yes"] = true, ["help"] = true, ["ok"] = true, ["okay"] = true, ["sure"] = true,
    ["accept"] = true, ["next"] = true, ["continue"] = true,
    ["giúp"] = true, ["giúp đỡ"] = true, ["đồng ý"] = true, ["có"] = true, ["tiếp"] = true, ["tiếp tục"] = true,
}

local function IsNegativeText(low)
    if NegativeExact[low] then return true end
    for _, w in ipairs({ "cancel", "nevermind", "decline", "exit", "close", "no" }) do
        if HasWord(low, w) then return true end
    end
    return false
end

local function IsPositiveOptionText(txt)
    local low = NormalizeText(txt)
    if low == "" then return false end
    if IsBlockedText(low) or IsNegativeText(low) then return false end
    if PositiveExact[low] then return true end
    for _, w in ipairs({ "help", "accept", "continue", "yes", "sure", "okay" }) do
        if HasWord(low, w) then return true end
    end
    for _, w in ipairs({ "giúp", "đồng ý", "tiếp tục" }) do
        if string.find(low, w, 1, true) then return true end
    end
    return false
end

local function GetButtonText(btn)
    if btn:IsA("TextButton") and btn.Text ~= "" then return btn.Text end
    local lbl = btn:FindFirstChildWhichIsA("TextLabel", true)
    return lbl and lbl.Text or ""
end

local function GuiHasBlockedText(root)
    for _, d in ipairs(root:GetDescendants()) do
        if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" and #d.Text <= 80 and IsBlockedText(d.Text) then
            return true
        end
    end
    return false
end

local function FireGuiButton(btn)
    if not btn then return end
    if firesignal then
        pcall(firesignal, btn.Activated)
        pcall(firesignal, btn.MouseButton1Click)
        pcall(firesignal, btn.MouseButton1Down)
        pcall(firesignal, btn.MouseButton1Up)
    elseif getconnections then
        for _, sig in ipairs({ btn.Activated, btn.MouseButton1Click }) do
            pcall(function()
                for _, c in ipairs(getconnections(sig)) do
                    pcall(function() c:Fire() end)
                end
            end)
        end
    end
end

--// ==========================================
--// QUEST UI READER + DIALOGUE HANDLER (1 LOOP DUY NHẤT)
--// ==========================================
local function GetQuestFrame()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    local main = pg and pg:FindFirstChild("Main")
    return main and main:FindFirstChild("Quest")
end

--// Đọc tiến độ x/y từ UI nhiệm vụ (kể cả khi UI đang bị ẩn)
local function ReadQuestProgress()
    local qFrame = GetQuestFrame()
    if not qFrame then return false end
    if tick() - State.QuestAcceptedAt < 0.8 then return false end -- tránh đọc text cũ của quest trước

    for _, obj in ipairs(qFrame:GetDescendants()) do
        if obj:IsA("TextLabel") and obj.Text ~= "" then
            local cur, max = string.match(obj.Text, "(%d+)%s*/%s*(%d+)")
            if cur and max then
                State.Kills = tonumber(cur) or State.Kills
                State.TargetKills = tonumber(max) or State.TargetKills
                State.UIProgressAt = tick()
                State.QuestUISeen = true
                return true
            end
        end
    end
    return false
end

local function ForceHideQuestUI()
    if not Config.ForceHideMainQuest then return end
    ReadQuestProgress()
    local qFrame = GetQuestFrame()
    if qFrame and qFrame.Visible then qFrame.Visible = false end
end

local function IsDialogueGui(gui)
    if not gui:IsA("ScreenGui") or not gui.Enabled then return false end
    local nl = string.lower(gui.Name)
    if nl == "main" or nl == "touchgui" or nl == "chat" then return false end
    if string.find(nl, "proximity", 1, true) then return false end
    if string.find(nl, "dialogue", 1, true) or string.find(nl, "prison", 1, true) then return true end
    return gui:FindFirstChild("DialogueWindow", true) ~= nil
end

local BadButtonNames = { "exit", "close", "cancel", "back", "decline" }
local function IsBadButtonName(name)
    local low = string.lower(name)
    if low == "no" then return true end
    for _, w in ipairs(BadButtonNames) do
        if string.find(low, w, 1, true) then return true end
    end
    return false
end

local function HandleDialogues()
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return end
    local canClick = Config.AutoAnswerDialogue and (tick() - State.LastDialogueClick >= 0.08)

    -- 1) Legacy Main.Dialogue
    local main = pg:FindFirstChild("Main")
    local legacy = main and main:FindFirstChild("Dialogue")
    if legacy and legacy.Visible and not GuiHasBlockedText(legacy) then
        local picked
        if canClick then
            for _, optName in ipairs({ "Option1", "Option2", "Option3", "Next" }) do
                local btn = legacy:FindFirstChild(optName, true)
                if btn and btn:IsA("GuiButton") and btn.Visible then
                    local txt = GetButtonText(btn)
                    if IsPositiveOptionText(txt) or ((optName == "Option1" or optName == "Next") and not IsNegativeText(NormalizeText(txt))) then
                        picked = btn
                        break
                    end
                end
            end
            if picked then
                State.LastDialogueClick = tick()
                FireGuiButton(picked)
            end
        end
        -- FIX: chỉ ẩn SAU khi đã bấm (không tranh nhau với loop khác)
        if Config.BlockDialogueUI and (picked or not Config.AutoAnswerDialogue) then
            legacy.Visible = false
        end
    end

    -- 2) React DialogueWindow mới
    for _, gui in ipairs(pg:GetChildren()) do
        if IsDialogueGui(gui) then
            local dw = gui:FindFirstChild("DialogueWindow", true)
            local root = dw or gui

            -- Popup có chữ Eat/Fruit/Store/Buy/Sell... -> KHÔNG đụng vào
            if not GuiHasBlockedText(root) then
                local clicked = false
                if canClick then
                    local fallback
                    for _, desc in ipairs(root:GetDescendants()) do
                        if desc:IsA("GuiButton") and desc.Visible then
                            local txt = GetButtonText(desc)
                            if IsPositiveOptionText(txt) then
                                State.LastDialogueClick = tick()
                                FireGuiButton(desc)
                                clicked = true
                                break
                            end
                            if dw and not fallback and not IsBadButtonName(desc.Name)
                                and not IsNegativeText(NormalizeText(txt)) and not IsBlockedText(txt) then
                                fallback = desc
                            end
                        end
                    end
                    -- fallback chỉ dùng cho DialogueWindow (không bấm bừa nút ngoài dialogue)
                    if not clicked and fallback then
                        State.LastDialogueClick = tick()
                        FireGuiButton(fallback)
                        clicked = true
                    end
                end

                if Config.BlockDialogueUI and dw and dw:IsA("GuiObject") and dw.Visible then
                    dw.Visible = false
                end
            end
        end
    end
end

task.spawn(function()
    while task.wait(0.04) do
        if Config.Enabled then
            pcall(HandleDialogues)
            pcall(ForceHideQuestUI)
        end
    end
end)

--// ==========================================
--// NON-BLOCKING REMOTE HELPER
--// ==========================================
local function InvokeWithTimeout(remote, timeoutSec, ...)
    local args = { ... }
    local nargs = select("#", ...)
    local done = false
    local result = nil
    task.spawn(function()
        local ok, res = pcall(function()
            return remote:InvokeServer(table.unpack(args, 1, nargs))
        end)
        if ok then result = res end
        done = true
    end)
    local t0 = tick()
    while not done and (tick() - t0) < (timeoutSec or 2.5) do
        task.wait(0.05)
    end
    return result, done
end

--// ==========================================
--// AUTO SELECT PIRATES TEAM
--// ==========================================
local function EnsurePiratesTeam()
    if not Config.AutoSelectPirates then return end
    local team = LocalPlayer.Team
    if not team or team.Name ~= "Pirates" then
        InvokeWithTimeout(CommF_, 3, "SetTeam", "Pirates")
        local t0 = tick()
        while (not LocalPlayer.Character or not LocalPlayer.Character:FindFirstChild("HumanoidRootPart")) and (tick() - t0) < 5 do
            task.wait(0.1)
        end
    end
end

if QuestUpdateRemote and QuestUpdateRemote:IsA("RemoteEvent") then
    QuestUpdateRemote.OnClientEvent:Connect(function(data)
        if type(data) == "table" and (data.Completed or data.Done) then
            State.HasQuest = false
            State.QuestUISeen = false
            State.Kills = 0
        end
    end)
end

--// ==========================================
--// CHARACTER PART CACHE (NOCLIP) + STABILIZER
--// ==========================================
local function CacheCharacterParts(char)
    table.clear(State.CharParts)
    if not char then return end
    for _, obj in ipairs(char:GetChildren()) do
        if obj:IsA("BasePart") then table.insert(State.CharParts, obj) end
    end
end

if LocalPlayer.Character then CacheCharacterParts(LocalPlayer.Character) end
LocalPlayer.CharacterAdded:Connect(function(char)
    char:WaitForChild("HumanoidRootPart", 10)
    CacheCharacterParts(char)
end)

RunService.Stepped:Connect(function()
    if not Config.Enabled then return end
    local char = LocalPlayer.Character
    if not char then return end

    for i = 1, #State.CharParts do
        local part = State.CharParts[i]
        if part and part.Parent and part.CanCollide then
            part.CanCollide = false
        end
    end

    local hrp = char:FindFirstChild("HumanoidRootPart")
    if hrp and not hrp:FindFirstChild("AxiomStabilizer") then
        local bv = Instance.new("BodyVelocity")
        bv.Name = "AxiomStabilizer"
        bv.MaxForce = Vector3.new(9e4, 9e4, 9e4)
        bv.P = 1250
        bv.Velocity = Vector3.zero
        bv.Parent = hrp
    end
end)

--// ==========================================
--// FRUIT GUARD: KHÔNG BAO GIỜ CẦM TRÁI TRÊN TAY
--// ==========================================
task.spawn(function()
    while task.wait(0.1) do
        if Config.Enabled and Config.FruitGuard then
            pcall(UnequipHeldFruit)
        end
    end
end)

--// ==========================================
--// BACKGROUND POWER UPGRADER
--// ==========================================
local LastBuso, LastKen, LastRace = 0, 0, 0

task.spawn(function()
    while task.wait(1.2) do
        if not Config.Enabled or not State.AntiLagDone then continue end

        pcall(function()
            if Config.AutoStats then
                local data = LocalPlayer:FindFirstChild("Data")
                local points = data and data:FindFirstChild("Points")
                local statsFolder = data and data:FindFirstChild("Stats")
                if points and points.Value > 0 then
                    local meleeObj = statsFolder and statsFolder:FindFirstChild("Melee")
                    local defObj = statsFolder and statsFolder:FindFirstChild("Defense")
                    local meleeLvl = (meleeObj and meleeObj:FindFirstChild("Level") and meleeObj.Level.Value) or 1
                    local defLvl = (defObj and defObj:FindFirstChild("Level") and defObj.Level.Value) or 1
                    local maxStat = Config.StatMax

                    if meleeLvl < maxStat or defLvl < maxStat then
                        local available = points.Value
                        if meleeLvl >= maxStat then
                            local addDef = math.min(available, maxStat - defLvl)
                            if addDef > 0 then InvokeWithTimeout(CommF_, 1.5, "AddPoint", "Defense", addDef) end
                        elseif defLvl >= maxStat then
                            local addMelee = math.min(available, maxStat - meleeLvl)
                            if addMelee > 0 then InvokeWithTimeout(CommF_, 1.5, "AddPoint", "Melee", addMelee) end
                        elseif available >= 4 then
                            local batch = math.min(available, 40)
                            local addMelee = math.min(math.floor(batch * Config.MeleeRatio), maxStat - meleeLvl)
                            local addDef = math.min(batch - addMelee, maxStat - defLvl)
                            if addMelee > 0 then InvokeWithTimeout(CommF_, 1.5, "AddPoint", "Melee", addMelee) end
                            if addDef > 0 then InvokeWithTimeout(CommF_, 1.5, "AddPoint", "Defense", addDef) end
                        else
                            local investedMelee = math.max(0, meleeLvl - 1)
                            local investedDef = math.max(0, defLvl - 1)
                            if investedMelee < (investedDef * 3) then
                                local addMelee = math.min(available, maxStat - meleeLvl)
                                if addMelee > 0 then InvokeWithTimeout(CommF_, 1.5, "AddPoint", "Melee", addMelee) end
                            else
                                local addDef = math.min(1, maxStat - defLvl)
                                if addDef > 0 then InvokeWithTimeout(CommF_, 1.5, "AddPoint", "Defense", addDef) end
                            end
                        end
                    end
                end
            end

            local char = LocalPlayer.Character
            if not char then return end
            local now = tick()

            if Config.AutoBusoHaki and not char:FindFirstChild("HasBuso") and now - LastBuso > 4 then
                LastBuso = now
                InvokeWithTimeout(CommF_, 1.5, "Buso")
            end

            if Config.AutoObservation and CommE and now - LastKen > 6 then
                local obsActive = false
                if IsObservationActiveFn and IsObservationActiveFn:IsA("BindableFunction") then
                    local ok, res = pcall(function() return IsObservationActiveFn:Invoke() end)
                    if ok and res == true then obsActive = true end
                end
                if not obsActive then
                    LastKen = now
                    pcall(CommE.FireServer, CommE, "Ken", true)
                end
            end

            if Config.AutoRaceAbility and now - LastRace > 5 then
                LastRace = now
                if CommE then pcall(CommE.FireServer, CommE, "ActivateAbility") end
                if ActivateRaceV4Event and ActivateRaceV4Event:IsA("BindableEvent") then
                    pcall(ActivateRaceV4Event.Fire, ActivateRaceV4Event)
                end
            end
        end)
    end
end)

--// ==========================================
--// EQUIP WEAPON (FIX: CHỈ CẦM MELEE, KHÔNG BAO GIỜ CẦM TRÁI)
--// ==========================================
local function EquipWeapon()
    local now = tick()
    if now - State.LastEquipCheck < 0.45 then return end
    State.LastEquipCheck = now

    local char = LocalPlayer.Character
    local backpack = LocalPlayer:FindFirstChild("Backpack")
    if not char or not backpack then return end

    UnequipHeldFruit()

    for _, item in ipairs(char:GetChildren()) do
        if item:IsA("Tool") and not IsFruitTool(item) and item.ToolTip == Config.WeaponType then
            return
        end
    end

    for _, item in ipairs(backpack:GetChildren()) do
        if item:IsA("Tool") and not IsFruitTool(item) and item.ToolTip == Config.WeaponType then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum then hum:EquipTool(item) end
            break
        end
    end
end

--// ==========================================
--// MOVEMENT & SPAWN/NPC FINDER
--// ==========================================
local FindDroppedFruit -- khai báo trước để TweenTo dùng

local function CancelActiveTween()
    if State.ActiveTween then
        pcall(function() State.ActiveTween:Cancel() end)
        State.ActiveTween = nil
    end
end

local function TweenTo(targetCFrame, interruptOnFruit)
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum or hum.Health <= 0 then return end

    CancelActiveTween()

    local dist = (hrp.Position - targetCFrame.Position).Magnitude
    if dist < 6 then
        hrp.CFrame = targetCFrame
        return
    end

    if dist > 400 and RequestStreamRemote then
        pcall(RequestStreamRemote.FireServer, RequestStreamRemote, targetCFrame.Position)
    end

    local duration = math.max(dist / Config.TweenSpeed, 0.05)
    local tween = TweenService:Create(hrp, TweenInfo.new(duration, Enum.EasingStyle.Linear), { CFrame = targetCFrame })
    State.ActiveTween = tween
    tween:Play()

    while tween.PlaybackState == Enum.PlaybackState.Playing do
        if not Config.Enabled or not hrp.Parent or hum.Health <= 0 then
            tween:Cancel()
            break
        end
        -- FIX: chỉ ngắt khi có trái CHƯA bị blacklist (tránh kẹt vô hạn)
        if interruptOnFruit and Config.AutoFruitSniper and not State.IsLootingFruit and FindDroppedFruit() then
            tween:Cancel()
            State.ActiveTween = nil
            return
        end
        task.wait(0.1)
    end
    State.ActiveTween = nil
end

local function GetNPCPositionByName(npcName, fallbackPos)
    local wsNpcs = workspace:FindFirstChild("NPCs")
    if wsNpcs then
        local bestPos, bestDist = nil, 250
        for _, npc in ipairs(wsNpcs:GetChildren()) do
            if npc.Name == npcName then
                local nHrp = npc:FindFirstChild("HumanoidRootPart")
                if nHrp then
                    local d = (nHrp.Position - fallbackPos).Magnitude
                    if d < bestDist then
                        bestDist = d
                        bestPos = nHrp.Position
                    end
                end
            end
        end
        if bestPos then return bestPos end
    end
    return fallbackPos
end

local function GetNearestMobSpawn(quest)
    local worldOrigin = workspace:FindFirstChild("_WorldOrigin")
    local enemySpawns = worldOrigin and worldOrigin:FindFirstChild("EnemySpawns")

    if enemySpawns then
        local bestPos, bestDist = nil, 350
        for _, sp in ipairs(enemySpawns:GetChildren()) do
            if sp:IsA("BasePart") then
                local spName = sp.Name
                if spName == quest.MobName or string.sub(spName, 1, #quest.MobName + 2) == (quest.MobName .. " [") then
                    local distFromCamp = (sp.Position - quest.SpawnPos).Magnitude
                    if distFromCamp < bestDist then
                        bestDist = distFromCamp
                        bestPos = sp.Position
                    end
                end
            end
        end
        if bestPos then return bestPos end
    end

    return quest.SpawnPos
end

--// ==========================================
--// SEQUENTIAL FIGHTING STYLE AUTO-BUYER
--// ==========================================
local function FindOwnedTool(toolName)
    local char = LocalPlayer.Character
    local backpack = LocalPlayer:FindFirstChild("Backpack")
    if char then
        local t = char:FindFirstChild(toolName)
        if t and t:IsA("Tool") then return t end
    end
    if backpack then
        local t = backpack:FindFirstChild(toolName)
        if t and t:IsA("Tool") then return t end
    end
    return nil
end

local function GetToolMastery(tool)
    if not tool then return 0 end
    local lvlObj = tool:FindFirstChild("Level")
    return (lvlObj and lvlObj.Value) or 0
end

local StyleResultTool = {
    BuyBlackLeg = "Black Leg",
    BuyElectro = "Electro",
    BuyFishmanKarate = "Fishman Karate",
}

local function CheckAndBuyFightingStyles()
    if not Config.AutoBuyFightingStyles then return false end
    if GetCurrentSea() ~= 1 then return false end -- 3 võ này chỉ mua ở Sea 1
    if tick() < State.StyleBackoffUntil then return false end
    if tick() - State.LastStyleCheck < 2.0 then return false end
    State.LastStyleCheck = tick()

    local data = LocalPlayer:FindFirstChild("Data")
    local beliObj = data and data:FindFirstChild("Beli")
    local beli = beliObj and beliObj.Value or 0

    local blackLeg = FindOwnedTool("Black Leg")
    local electro = FindOwnedTool("Electro")
    local fishman = FindOwnedTool("Fishman Karate")

    local targetNPC, targetPos, remoteArg, prevTool = nil, nil, nil, nil

    if fishman then
        return false
    elseif electro then
        if GetToolMastery(electro) >= 400 and beli >= 750000 then
            targetNPC = "Water Kung-fu Teacher"
            targetPos = Vector3.new(61580, 18, 989)
            remoteArg = "BuyFishmanKarate"
            prevTool = electro
        end
    elseif blackLeg then
        if GetToolMastery(blackLeg) >= 400 and beli >= 500000 then
            targetNPC = "Mad Scientist"
            targetPos = Vector3.new(-5380, 13, -2148)
            remoteArg = "BuyElectro"
            prevTool = blackLeg
        end
    else
        if beli >= 150000 then
            targetNPC = "Dark Step Teacher"
            targetPos = Vector3.new(-981, 13, 3982)
            remoteArg = "BuyBlackLeg"
        end
    end

    if not remoteArg then return false end

    State.IsBuyingStyle = true
    ResetTarget()
    CancelActiveTween()

    local ok, err = pcall(function()
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if hum and prevTool and prevTool.Parent == char then
            hum:UnequipTools()
            task.wait(0.1)
        end

        local npcPos = GetNPCPositionByName(targetNPC, targetPos)
        TweenTo(CFrame.new(npcPos + Vector3.new(0, 3, 4)), true)

        if Config.Enabled and not State.IsLootingFruit then
            InvokeWithTimeout(CommF_, 2.5, remoteArg)
            task.wait(0.5)
        end
    end)
    if not ok then warn("[Kaitun] Lỗi mua võ:", err) end

    -- Kiểm tra mua thành công chưa; thất bại 3 lần -> nghỉ 3 phút
    local resultName = StyleResultTool[remoteArg]
    if resultName and FindOwnedTool(resultName) then
        State.StyleAttempts[remoteArg] = 0
    else
        State.StyleAttempts[remoteArg] = (State.StyleAttempts[remoteArg] or 0) + 1
        if State.StyleAttempts[remoteArg] >= 3 then
            State.StyleAttempts[remoteArg] = 0
            State.StyleBackoffUntil = tick() + 180
        end
    end

    State.IsBuyingStyle = false
    return true
end

--// ==========================================
--// DEVIL FRUIT SNIPER & AUTO STORE
--// ==========================================
FindDroppedFruit = function()
    if not Config.AutoFruitSniper then return nil end
    for _, obj in ipairs(workspace:GetChildren()) do
        if (obj:IsA("Tool") or obj:IsA("Model"))
            and not State.IgnoredFruits[obj]
            and string.find(obj.Name, "Fruit", 1, true) then
            local handle = obj:FindFirstChild("Handle")
            if handle and handle:IsA("BasePart") then
                return obj, handle
            end
        end
    end
    return nil
end

local function GetFruitStoreName(fruitTool)
    local attr = fruitTool:GetAttribute("OriginalName")
    if type(attr) == "string" and attr ~= "" then
        return attr
    end
    local clean = string.gsub(fruitTool.Name, " Fruit$", "")
    if clean ~= "" then
        return clean .. "-" .. clean
    end
    return fruitTool.Name
end

local function IsFruitAlreadyStored(storeName, rawToolName)
    local inv = InvokeWithTimeout(CommF_, 2.5, "getInventoryFruits")
    if type(inv) == "table" then
        for _, item in pairs(inv) do
            if type(item) == "table" and type(item.Name) == "string" and item.Name ~= "" then
                if item.Name == storeName or item.Name == rawToolName or string.find(rawToolName, item.Name, 1, true) then
                    return true
                end
            end
        end
    end
    return false
end

local function HandleDevilFruitPickupAndStore()
    local fruitObj, handle = FindDroppedFruit()
    if not fruitObj or not handle then return false end

    -- Mỗi trái thử tối đa 4 lần, sau đó bỏ qua (tránh kẹt vòng lặp)
    local attempts = (State.FruitAttempts[fruitObj] or 0) + 1
    State.FruitAttempts[fruitObj] = attempts
    if attempts > 4 then
        State.IgnoredFruits[fruitObj] = true
        return false
    end

    State.IsLootingFruit = true
    ResetTarget()
    CancelActiveTween()

    local ok, err = pcall(function()
        local char = LocalPlayer.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end

        TweenTo(handle.CFrame, false)

        if firetouchinterest and handle.Parent then
            pcall(function()
                firetouchinterest(hrp, handle, 0)
                task.wait()
                firetouchinterest(hrp, handle, 1)
            end)
        end
        task.wait(0.35)

        -- Trả mọi trái đang cầm về Backpack ngay (KHÔNG để trên tay)
        UnequipHeldFruit()
        task.wait(0.1)

        local backpack = LocalPlayer:FindFirstChild("Backpack")
        local pickedFruit = nil
        for _, container in ipairs({ backpack, char }) do
            if container then
                for _, item in ipairs(container:GetChildren()) do
                    if IsFruitTool(item) and not State.IgnoredFruits[item] then
                        pickedFruit = item
                        break
                    end
                end
            end
            if pickedFruit then break end
        end

        if pickedFruit then
            local storeName = GetFruitStoreName(pickedFruit)
            if IsFruitAlreadyStored(storeName, pickedFruit.Name) then
                -- Đã có trong kho -> giữ nguyên, không đụng nữa
                State.IgnoredFruits[pickedFruit] = true
            else
                InvokeWithTimeout(CommF_, 2.5, "StoreFruit", storeName, pickedFruit)
                task.wait(0.2)
                if pickedFruit.Parent then
                    State.IgnoredFruits[pickedFruit] = true
                end
            end
        end
    end)
    if not ok then warn("[Kaitun] Lỗi nhặt trái:", err) end

    UnequipHeldFruit()
    State.IsLootingFruit = false
    return true
end

--// ==========================================
--// QUEST & MOB LOGIC
--// ==========================================
local function GetQuestForLevel()
    local data = LocalPlayer:FindFirstChild("Data")
    local lvlObj = data and data:FindFirstChild("Level")
    local lvl = lvlObj and lvlObj.Value or 1
    local sea = GetCurrentSea()
    local fallback = nil

    for _, q in ipairs(QuestTable) do
        if q.Sea == sea then
            fallback = q
            if lvl >= q.Min and lvl <= q.Max then
                return q
            end
        end
    end
    return fallback or QuestTable[1]
end

local function AcceptQuestBlindOnce(quest)
    local npcPos = GetNPCPositionByName(quest.NPC, quest.QuestPos)
    TweenTo(CFrame.new(npcPos + Vector3.new(0, 3, 4)), true)
    if not Config.Enabled or FindDroppedFruit() then return end

    InvokeWithTimeout(CommF_, 2.5, "StartQuest", quest.QuestName, quest.QuestIndex)
    task.wait(0.3)

    State.CurrentQuest = quest
    State.Kills = 0
    State.TargetKills = quest.RequiredKills
    State.QuestUISeen = false
    State.UIProgressAt = 0
    State.QuestAcceptedAt = tick()
    State.HasQuest = true
    table.clear(State.CountedDead)
end

local function IsValidLiveMob(mob, mobName, enemies)
    if not mob or not enemies or mob.Parent ~= enemies or mob.Name ~= mobName then return false end
    local hum = mob:FindFirstChildOfClass("Humanoid")
    local mHrp = mob:FindFirstChild("HumanoidRootPart")
    local head = mob:FindFirstChild("Head")
    if not hum or hum.Health <= 0 or hum:GetState() == Enum.HumanoidStateType.Dead then return false end
    if not mHrp or not head then return false end
    return true, hum, mHrp
end

local function GetNearestEnemy(mobName)
    local enemies = workspace:FindFirstChild("Enemies")
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not enemies or not hrp then return nil end

    local bestMob, bestDist = nil, math.huge
    for _, mob in ipairs(enemies:GetChildren()) do
        local ok, _, mHrp = IsValidLiveMob(mob, mobName, enemies)
        if ok then
            local d = (hrp.Position - mHrp.Position).Magnitude
            if d < bestDist then
                bestDist = d
                bestMob = mob
            end
        end
    end
    return bestMob
end

local function LockRealBody(mob, hum, mHrp, anchorCFrame)
    if sethiddenproperty then
        pcall(sethiddenproperty, LocalPlayer, "SimulationRadius", math.huge)
    end

    mHrp.CanCollide = false
    hum.WalkSpeed = 0
    hum.JumpPower = 0
    if hum.Sit then hum.Sit = false end

    local bv = mHrp:FindFirstChild("AxiomMobLock")
    if not bv then
        bv = Instance.new("BodyVelocity")
        bv.Name = "AxiomMobLock"
        bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
        bv.Velocity = Vector3.zero
        bv.Parent = mHrp
    end

    mHrp.CFrame = anchorCFrame
end

local function BringNearbyMobsAndBuildHitTable(primaryTarget, mobName)
    local enemies = workspace:FindFirstChild("Enemies")
    local pOk, pHum, pHrp = IsValidLiveMob(primaryTarget, mobName, enemies)
    if not pOk then return nil end

    LockRealBody(primaryTarget, pHum, pHrp, pHrp.CFrame)
    local hitTable = { { primaryTarget, pHrp } }
    local groupedMobs = { primaryTarget }

    if Config.BringMobs and Config.MaxBringCount > 1 and enemies then
        local candidates = {}
        for _, mob in ipairs(enemies:GetChildren()) do
            if mob ~= primaryTarget then
                local ok, mHum, mHrp = IsValidLiveMob(mob, mobName, enemies)
                if ok then
                    local dist = (pHrp.Position - mHrp.Position).Magnitude
                    if dist <= Config.BringRadius then
                        table.insert(candidates, { mob = mob, hum = mHum, hrp = mHrp, dist = dist })
                    end
                end
            end
        end

        table.sort(candidates, function(a, b) return a.dist < b.dist end)

        for i = 1, math.min(Config.MaxBringCount - 1, #candidates) do
            local entry = candidates[i]
            LockRealBody(entry.mob, entry.hum, entry.hrp, pHrp.CFrame)
            table.insert(hitTable, { entry.mob, entry.hrp })
            table.insert(groupedMobs, entry.mob)
        end
    end

    return hitTable, groupedMobs
end

--// Đếm kill thủ công CHỈ khi UI nhiệm vụ không cung cấp số (tránh đếm đôi)
local function CountDeadInGroup(group)
    if tick() - State.UIProgressAt < 2 then return end
    for _, gMob in ipairs(group) do
        if not State.CountedDead[gMob] then
            local gHum = gMob:FindFirstChildOfClass("Humanoid")
            if not gMob.Parent or not gHum or gHum.Health <= 0 then
                State.CountedDead[gMob] = true
                State.Kills = State.Kills + 1
            end
        end
    end
end

--// ==========================================
--// AUTO CHUYỂN SEA (SEA 1 -> 2 Ở LV 700, SEA 2 -> 3 Ở LV 1500)
--// ==========================================
local SeaCfg = {
    DetectiveFallback = Vector3.new(4854, 5, 740),          -- Prison (Sea 1), NPC thật được tìm theo tên
    IceDoorPos = Vector3.new(1347.7, 37.4, -1325.6),        -- Cửa gỗ phòng Ice Admiral (Frozen Village)
}

local function GetPlayerLevel()
    local data = LocalPlayer:FindFirstChild("Data")
    local lvlObj = data and data:FindFirstChild("Level")
    return lvlObj and lvlObj.Value or 1
end

local function ShouldDoSeaStep()
    if not Config.AutoSeaTravel then return false end
    if State.IsDoingSeaQuest or tick() < State.SeaBackoffUntil then return false end
    local lvl, sea = GetPlayerLevel(), GetCurrentSea()
    if sea == 1 and lvl >= Config.Sea2Level then return true end
    if sea == 2 and lvl >= Config.Sea3Level then return true end
    return false
end

--// Tự chạy lại script sau khi teleport sang Sea mới
local function QueueAutoExecOnce()
    if State.AutoExecQueued then return end
    if queue_on_teleport and type(Config.AutoExecSource) == "string" and Config.AutoExecSource ~= "" then
        State.AutoExecQueued = true
        pcall(queue_on_teleport, Config.AutoExecSource)
    end
end
pcall(function()
    LocalPlayer.OnTeleport:Connect(QueueAutoExecOnce)
end)

local function TryTravel(remoteName)
    SetStatus("Đang chuyển Sea (" .. remoteName .. ")...")
    QueueAutoExecOnce()
    InvokeWithTimeout(CommF_, 4, remoteName)
    task.wait(3) -- nếu teleport thành công thì game đóng ở đây
end

--// Tìm boss trong Enemies theo tên (không phân biệt hoa thường)
local function FindBoss(namePart, excludePart)
    local enemies = workspace:FindFirstChild("Enemies")
    if not enemies then return nil end
    local want = string.lower(namePart)
    local skip = excludePart and string.lower(excludePart)
    for _, mob in ipairs(enemies:GetChildren()) do
        local low = string.lower(mob.Name)
        if string.find(low, want, 1, true) and not (skip and string.find(low, skip, 1, true)) then
            local hum = mob:FindFirstChildOfClass("Humanoid")
            local mHrp = mob:FindFirstChild("HumanoidRootPart")
            if hum and hum.Health > 0 and mHrp then
                return mob, hum, mHrp
            end
        end
    end
    return nil
end

--// Đánh boss: trả về true nếu đã đánh được (boss chết / xuống nửa máu), false nếu boss không xuất hiện
local function FightBoss(opts)
    local t0 = tick()
    local fought = false
    while Config.Enabled and (tick() - t0) < (opts.timeout or 120) do
        if FindDroppedFruit() then break end -- nhường vòng chính đi nhặt trái, quay lại sau

        local char = LocalPlayer.Character
        local pHrp = char and char:FindFirstChild("HumanoidRootPart")
        local pHum = char and char:FindFirstChildOfClass("Humanoid")
        if not pHrp or not pHum or pHum.Health <= 0 then break end

        local boss, bHum, bHrp = FindBoss(opts.name, opts.exclude)
        if not boss then
            if fought then
                ResetTarget()
                return true -- boss biến mất sau khi đã đánh = đã chết
            end
            if (tick() - t0) > (opts.spawnWait or 10) then break end
            task.wait(0.3)
        else
            fought = true
            EquipWeapon()
            State.CurrentTarget = boss
            State.CachedTargetPart = bHrp
            State.CachedHitTable = { { boss, bHrp } }

            if opts.stopAtHalf and bHum.Health <= bHum.MaxHealth * 0.5 then
                ResetTarget()
                return true
            end

            local hoverCF = bHrp.CFrame * Config.FarmOffset
            if (pHrp.Position - hoverCF.Position).Magnitude > 22 then
                TweenTo(hoverCF, false)
            else
                pHrp.CFrame = hoverCF
            end
            task.wait(0.03)
        end
    end
    ResetTarget()
    return fought
end

--// SEA 1 -> SEA 2
local function DoSea2Quest()
    -- 0. Nếu đã đủ điều kiện từ trước thì đi luôn
    SetStatus("Sea 2: kiểm tra điều kiện...")
    TryTravel("TravelDressrosa")

    -- 1. Nhận Key từ Military Detective
    local key = FindOwnedTool("Key")
    if not key then
        SetStatus("Sea 2: nhận Key từ Military Detective")
        local pos = GetNPCPositionByName("Military Detective", SeaCfg.DetectiveFallback)
        TweenTo(CFrame.new(pos + Vector3.new(0, 3, 4)), true)
        for _ = 1, 3 do
            InvokeWithTimeout(CommF_, 3, "DressrosaQuestProgress", "Detective")
            task.wait(0.6)
            key = FindOwnedTool("Key")
            if key then break end
        end
    end
    if not key then
        SetStatus("Sea 2: không nhận được Key, sẽ thử lại sau")
        return
    end

    -- 2. Cầm Key đến cửa để mở phòng Ice Admiral
    SetStatus("Sea 2: mở cửa phòng Ice Admiral")
    TweenTo(CFrame.new(SeaCfg.IceDoorPos + Vector3.new(0, 3, 0)), true)
    local t0 = tick()
    while Config.Enabled and (tick() - t0) < 8 and not FindBoss("Ice Admiral", "awakened") do
        local char = LocalPlayer.Character
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        local k = FindOwnedTool("Key")
        if hum and k and k.Parent ~= char then
            pcall(function() hum:EquipTool(k) end)
        end
        task.wait(0.3)
    end

    -- 3. Đánh Ice Admiral
    SetStatus("Sea 2: đánh Ice Admiral")
    local fought = FightBoss({ name = "Ice Admiral", exclude = "awakened", timeout = 150, spawnWait = 10 })

    -- 4. Về Sea 2
    if fought then
        SetStatus("Sea 2: xong Ice Admiral, đang chuyển Sea")
        task.wait(1)
        TryTravel("TravelDressrosa")
    end
end

--// SEA 2 -> SEA 3 (best effort: phụ thuộc điều kiện bạn đã làm trong game)
local function DoSea3Quest()
    SetStatus("Sea 3: kiểm tra điều kiện...")
    TryTravel("TravelZou")

    -- Don Swan (nếu boss đang có sẵn trong map)
    if FindBoss("Don Swan") then
        SetStatus("Sea 3: đánh Don Swan")
        FightBoss({ name = "Don Swan", timeout = 240, spawnWait = 5 })
    end

    -- King Red Head -> rip_indra (đánh xuống nửa máu)
    SetStatus("Sea 3: bắt đầu nhiệm vụ rip_indra")
    InvokeWithTimeout(CommF_, 3, "ZQuestProgress", "Check")
    InvokeWithTimeout(CommF_, 3, "ZQuestProgress", "Begin")
    task.wait(2)

    if FindBoss("rip_indra", "true form") then
        SetStatus("Sea 3: đánh rip_indra")
        FightBoss({ name = "rip_indra", exclude = "true form", timeout = 240, spawnWait = 15, stopAtHalf = true })
        task.wait(3)
    end

    SetStatus("Sea 3: đang chuyển Sea")
    InvokeWithTimeout(CommF_, 3, "ZQuestProgress", "Check")
    TryTravel("TravelZou")
end

local function RunSeaStep()
    local sea = GetCurrentSea()
    State.IsDoingSeaQuest = true
    State.HasQuest = false
    ResetTarget()
    CancelActiveTween()

    local ok, err = pcall(function()
        if sea == 1 then DoSea2Quest() else DoSea3Quest() end
    end)
    if not ok then warn("[Kaitun] Lỗi chuyển Sea:", err) end

    State.IsDoingSeaQuest = false
    ResetTarget()
    State.SeaBackoffUntil = tick() + (sea == 1 and Config.Sea2RetryDelay or Config.Sea3RetryDelay)
    SetStatus("Chưa chuyển được Sea, quay lại farm và thử lại sau")
end

--// ==========================================
--// FAST ATTACK ENGINE
--// ==========================================
task.spawn(function()
    while true do
        if Config.Enabled and State.AntiLagDone and not State.IsLootingFruit and not State.IsBuyingStyle
            and Config.UltraFastAttack and State.CurrentTarget and State.CachedTargetPart and State.CachedHitTable then
            local target = State.CurrentTarget
            local targetPart = State.CachedTargetPart
            local hum = target.Parent and target:FindFirstChildOfClass("Humanoid")
            local char = LocalPlayer.Character
            local hrp = char and char:FindFirstChild("HumanoidRootPart")

            if hum and hum.Health > 0 and targetPart.Parent and hrp then
                if (hrp.Position - targetPart.Position).Magnitude <= Config.AttackRange then
                    for _ = 1, Config.BurstHitsPerTick do
                        pcall(RegisterAttack.FireServer, RegisterAttack, 0)
                        pcall(RegisterHit.FireServer, RegisterHit, targetPart, State.CachedHitTable)
                    end
                end
            end
            task.wait(Config.AttackInterval)
        else
            task.wait(0.05)
        end
    end
end)

--// ==========================================
--// MAIN AUTO-FARM (MỖI VÒNG BỌC PCALL)
--// ==========================================
local function FarmStep()
    if not Config.Enabled then
        ResetTarget()
        return
    end

    if HandleDevilFruitPickupAndStore() then return end

    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not char or not hrp or not hum or hum.Health <= 0 then
        ResetTarget()
        task.wait(0.5)
        return
    end

    if CheckAndBuyFightingStyles() then return end

    if ShouldDoSeaStep() then
        RunSeaStep()
        return
    end

    ReadQuestProgress()

    local quest = GetQuestForLevel()
    SetStatus(string.format("Lv %d | Sea %d | %s | %d/%d", GetPlayerLevel(), GetCurrentSea(), quest.MobName, State.Kills, State.TargetKills))
    if not State.HasQuest or not State.CurrentQuest
        or State.CurrentQuest.QuestName ~= quest.QuestName
        or State.CurrentQuest.QuestIndex ~= quest.QuestIndex then
        ResetTarget()
        AcceptQuestBlindOnce(quest)
        return
    end

    if State.Kills >= State.TargetKills then
        ResetTarget()
        State.HasQuest = false
        State.QuestUISeen = false
        State.Kills = 0
        task.wait(0.2)
        return
    end

    local target = GetNearestEnemy(quest.MobName)
    if not target then
        ResetTarget()
        local spawnPos = GetNearestMobSpawn(quest)
        local waitPos = CFrame.new(spawnPos + Vector3.new(0, 18, 0))
        if (hrp.Position - waitPos.Position).Magnitude > 14 then
            TweenTo(waitPos, true)
        end
        return
    end

    local targetPart = target:FindFirstChild("HumanoidRootPart")
    if not targetPart then return end

    State.CurrentTarget = target
    State.CachedTargetPart = targetPart
    EquipWeapon()

    local activeGroup = { target }
    local startedAt = tick()

    while Config.Enabled and State.HasQuest and target.Parent do
        if tick() - startedAt > Config.MaxTargetTime then break end -- tránh kẹt 1 con

        if FindDroppedFruit() or CheckAndBuyFightingStyles() or ShouldDoSeaStep() then
            break
        end

        ReadQuestProgress()
        if not State.HasQuest or State.Kills >= State.TargetKills then
            break
        end

        local tHum = target:FindFirstChildOfClass("Humanoid")
        local tHrp = target:FindFirstChild("HumanoidRootPart")
        local pChar = LocalPlayer.Character
        local pHrp = pChar and pChar:FindFirstChild("HumanoidRootPart")
        local pHum = pChar and pChar:FindFirstChildOfClass("Humanoid")

        if not tHum or tHum.Health <= 0 or not tHrp or not pHrp or not pHum or pHum.Health <= 0 then
            break
        end

        EquipWeapon()

        local hitTable, grouped = BringNearbyMobsAndBuildHitTable(target, quest.MobName)
        if hitTable then
            State.CachedHitTable = hitTable
            activeGroup = grouped
        end

        CountDeadInGroup(activeGroup)
        if State.Kills >= State.TargetKills then break end

        local hoverCF = tHrp.CFrame * Config.FarmOffset
        if (pHrp.Position - hoverCF.Position).Magnitude > 22 then
            TweenTo(hoverCF, true)
        else
            pHrp.CFrame = hoverCF
        end

        task.wait(0.03)
    end

    CountDeadInGroup(activeGroup)
    ResetTarget()

    if State.Kills >= State.TargetKills then
        State.HasQuest = false
        State.QuestUISeen = false
        State.Kills = 0
    end
end

task.spawn(function()
    EnsurePiratesTeam()

    while Config.SuperAntiLag and not State.AntiLagDone do
        task.wait(0.1)
    end

    while task.wait(0.05) do
        local ok, err = pcall(FarmStep)
        if not ok then
            State.IsLootingFruit = false
            State.IsBuyingStyle = false
            ResetTarget()
            warn("[Kaitun] Lỗi vòng farm (tự chạy lại):", err)
            task.wait(0.5)
        end
    end
end)
