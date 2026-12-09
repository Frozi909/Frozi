-- =========================================================
-- MM2 Mobile Script v5 — Delta Executor
-- ESP + Auto Gun + Auto Weapon (Auto-Aim) + Fly + NoClip
-- =========================================================
local g = getgenv or (function() return _G end)
if g().MM2V5 then return end
g().MM2V5 = true

local plrs = game:GetService("Players")
local run = game:GetService("RunService")
local uis = game:GetService("UserInputService")
local lp = plrs.LocalPlayer

local C = {esp=false, autogun=false, autoweapon=false, fly=false, noclip=false, speed=80}
local PURPLE = Color3.fromRGB(180,50,255)
local GREEN = Color3.fromRGB(0,220,100)
local GRAY = Color3.fromRGB(60,60,80)
local IMG = "rbxassetid://124072245683687"

local espT = {}
local flyConn, ncConn
local bv, bg
local guiOpen = false
local flyDir = {w=false, a=false, s=false, d=false}
local flyBtns = nil

local autoGunState = "idle"
local basePos = nil

local function getRole(plr)
    local char = plr.Character
    if not char then return "Innocent" end
    local backpack = plr.Backpack
    local hasKnife = false
    local hasGun = false
    local function checkTools(parent)
        for _, child in ipairs(parent:GetChildren()) do
            if child:IsA("Tool") then
                local name = child.Name:lower()
                if name:find("knife") or name:find("red") then hasKnife = true end
                if name:find("gun") or name:find("sheriff") or name:find("revolver") then hasGun = true end
            end
        end
    end
    checkTools(char)
    checkTools(backpack)
    if hasKnife then return "Murderer" end
    if hasGun then return "Sheriff" end
    return "Innocent"
end

local function getRoleColor(role)
    if role == "Murderer" then return Color3.fromRGB(255,50,50) end
    if role == "Sheriff" then return Color3.fromRGB(50,100,255) end
    return Color3.fromRGB(50,255,50)
end

local function espLoop()
    if not C.esp then return end
    local lc = lp.Character
    local lr = lc and lc:FindFirstChild("HumanoidRootPart")
    if not lr then return end
    for _,p in ipairs(plrs:GetPlayers()) do
        if p~=lp then
            local ch = p.Character
            local rt = ch and ch:FindFirstChild("HumanoidRootPart")
            local hm = ch and ch:FindFirstChild("Humanoid")
            if ch and rt and hm and hm.Health>0 then
                if (rt.Position-lr.Position).Magnitude<=1000 then
                    local role = getRole(p)
                    local color = getRoleColor(role)
                    if not espT[p] or not espT[p].Parent then
                        local h = Instance.new("Highlight")
                        h.Name="MM2_ESP"
                        h.Adornee=ch
                        h.FillColor=color
                        h.FillTransparency=0.55
                        h.OutlineColor=color
                        h.OutlineTransparency=0
                        h.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop
                        h.Parent=ch
                        espT[p]=h
                    else
                        espT[p].FillColor = color
                        espT[p].OutlineColor = color
                    end
                elseif espT[p] then
                    espT[p]:Destroy(); espT[p]=nil
                end
            elseif espT[p] then
                espT[p]:Destroy(); espT[p]=nil
            end
        end
    end
end

local function findDroppedGun()
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj:IsA("Tool") and (obj.Name:lower():find("gun") or obj.Name:lower():find("revolver")) then
            local parent = obj.Parent
            local isHeld = false
            for _, p in ipairs(plrs:GetPlayers()) do
                if parent == p.Character or parent == p.Backpack then
                    isHeld = true
                    break
                end
            end
            if not isHeld and obj:FindFirstChild("Handle") then
                return obj
            end
        end
    end
    return nil
end

local function hasGunInInventory()
    for _, t in ipairs(lp.Backpack:GetChildren()) do
        if t:IsA("Tool") and (t.Name:lower():find("gun") or t.Name:lower():find("revolver")) then return true end
    end
    local char = lp.Character
    if char then
        local t = char:FindFirstChildOfClass("Tool")
        if t and (t.Name:lower():find("gun") or t.Name:lower():find("revolver")) then return true end
    end
    return false
end

local function autoGunLoop()
    if not C.autogun then
        autoGunState = "idle"
        basePos = nil
        return
    end
    local char = lp.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    if autoGunState == "idle" then
        local gun = findDroppedGun()
        if gun then
            basePos = hrp.CFrame
            hrp.CFrame = CFrame.new(gun.Handle.Position + Vector3.new(0, 3, 0))
            autoGunState = "toGun"
        end
    elseif autoGunState == "toGun" then
        if hasGunInInventory() then
            autoGunState = "toBase"
        end
    elseif autoGunState == "toBase" then
        if basePos then
            hrp.CFrame = basePos
        end
        autoGunState = "idle"
        basePos = nil
    end
end

local function findTarget(role)
    local char = lp.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil end
    local best = nil
    local bestDist = math.huge
    for _,p in ipairs(plrs:GetPlayers()) do
        if p~=lp then
            local ech = p.Character
            local ehrp = ech and ech:FindFirstChild("HumanoidRootPart")
            local ehm = ech and ech:FindFirstChild("Humanoid")
            if ech and ehrp and ehm and ehm.Health>0 then
                local myRole = getRole(p)
                if (role == "Murderer" and myRole == "Sheriff") or (role == "Sheriff" and myRole == "Murderer") then
                    local dist = (ehrp.Position-hrp.Position).Magnitude
                    if dist < bestDist then
                        bestDist = dist
                        best = {plr=p, char=ech, hrp=ehrp, dist=dist}
                    end
                end
            end
        end
    end
    return best
end

local function hasLineOfSight(targetHrp)
    local char = lp.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp then return false end
    local direction = targetHrp.Position - hrp.Position
    local rayParams = RaycastParams.new()
    rayParams.FilterDescendantsInstances = {char}
    rayParams.FilterType = Enum.RaycastFilterType.Exclude
    local result = workspace:Raycast(hrp.Position, direction, rayParams)
    if result and result.Instance then
        if not targetHrp:IsDescendantOf(result.Instance.Parent) and result.Instance.Parent ~= targetHrp.Parent then
            return false
        end
    end
    return true
end

local function equipTool(name)
    local char = lp.Character
    if not char then return nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return nil end
    local tool = char:FindFirstChild(name) or lp.Backpack:FindFirstChild(name)
    if tool then
        if tool.Parent ~= char then pcall(function() hum:EquipTool(tool) end) end
        return tool
    end
    return nil
end

local function unequipTools()
    local char = lp.Character
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then pcall(function() hum:UnequipTools() end) end
    end
end

local function autoWeaponLoop()
    if not C.autoweapon then return end
    local myRole = getRole(lp)
    
    if myRole == "Sheriff" then
        local murderer = findTarget("Sheriff")
        if murderer and murderer.dist <= 150 then
            if hasLineOfSight(murderer.hrp) then
                -- AUTO AIM: наводим камеру на голову убийцы
                local cam = workspace.CurrentCamera
                local targetPos = murderer.hrp.Position + Vector3.new(0, 2, 0)
                cam.CFrame = CFrame.new(cam.CFrame.Position, targetPos)
                
                local gun = equipTool("Gun") or equipTool("Revolver")
                if gun then 
                    pcall(function() gun:Activate() end) 
                end
            end
        end
    elseif myRole == "Murderer" then
        local sheriff = findTarget("Murderer")
        local char = lp.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        local closestPlayer = nil
        local closestDist = 15
        for _,p in ipairs(plrs:GetPlayers()) do
            if p~=lp then
                local ech = p.Character
                local ehrp = ech and ech:FindFirstChild("HumanoidRootPart")
                local ehm = ech and ech:FindFirstChild("Humanoid")
                if ech and ehrp and ehm and ehm.Health>0 then
                    local dist = (ehrp.Position-hrp.Position).Magnitude
                    if dist < closestDist then
                        closestDist = dist
                        closestPlayer = {char=ech, hrp=ehrp}
                    end
                end
            end
        end
        if closestPlayer then
            local knife = equipTool("Knife") or equipTool("Red Knife")
            if knife then
                pcall(function() knife:Activate() end)
                task.wait(0.1)
                unequipTools()
            end
        elseif sheriff and sheriff.dist > 20 then
            local knife = equipTool("Knife") or equipTool("Red Knife")
            if knife then pcall(function() knife:Activate() end) end
        end
    end
end

local function flyStart()
    local ch = lp.Character
    if not ch then return end
    local root = ch:FindFirstChild("HumanoidRootPart")
    local hum = ch:FindFirstChildOfClass("Humanoid")
    if not root or not hum then return end
    hum.PlatformStand = true
    bv = Instance.new("BodyVelocity")
    bv.MaxForce = Vector3.new(1e5,1e5,1e5)
    bv.Velocity = Vector3.zero
    bv.Parent = root
    bg = Instance.new("BodyGyro")
    bg.MaxTorque = Vector3.new(1e5,1e5,1e5)
    bg.P = 1e4
    bg.CFrame = root.CFrame
    bg.Parent = root
    flyConn = run.RenderStepped:Connect(function()
        if not C.fly or not bv or not bg then return end
        local cam = workspace.CurrentCamera
        if not cam then return end
        bg.CFrame = cam.CFrame
        local dir = Vector3.zero
        if flyDir.w then dir = dir + cam.CFrame.LookVector end
        if flyDir.s then dir = dir - cam.CFrame.LookVector end
        if flyDir.a then dir = dir - cam.CFrame.RightVector end
        if flyDir.d then dir = dir + cam.CFrame.RightVector end
        bv.Velocity = dir.Magnitude>0.01 and dir.Unit*C.speed or Vector3.zero
    end)
end

local function flyStop()
    if flyConn then flyConn:Disconnect(); flyConn=nil end
    if bv then bv:Destroy(); bv=nil end
    if bg then bg:Destroy(); bg=nil end
    local ch = lp.Character
    if ch then
        local hum = ch:FindFirstChildOfClass("Humanoid")
        if hum then
            hum.PlatformStand = false
            pcall(function() hum:ChangeState(Enum.HumanoidStateType.GettingUp) end)
        end
    end
    flyDir = {w=false, a=false, s=false, d=false}
    if flyBtns then flyBtns.Visible = false end
end

local function ncStart()
    ncConn = run.Stepped:Connect(function()
        if not C.noclip then return end
        local ch = lp.Character
        if not ch then return end
        local hrp = ch:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        local ray = Ray.new(hrp.Position, Vector3.new(0,-3,0))
        local hit = workspace:FindPartOnRay(ray, ch)
        for _,p in ipairs(ch:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = (hit and p==hit) end
        end
    end)
end

local function ncStop()
    if ncConn then ncConn:Disconnect(); ncConn=nil end
    local ch = lp.Character
    if ch then
        for _,p in ipairs(ch:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide=true end
        end
    end
end

local starts = {esp=function() end, autogun=function() end, autoweapon=function() end, fly=flyStart, noclip=ncStart}
local stops = {
    esp=function() for _,v in pairs(espT) do if v and v.Parent then v:Destroy() end end espT={} end,
    autogun=function() autoGunState="idle"; basePos=nil end,
    autoweapon=function() end,
    fly=flyStop, noclip=ncStop
}
local labels = {esp="ESP", autogun="AUTO GUN", autoweapon="AUTO WEAPON", fly="FLY", noclip="NOCLIP"}
local btns = {}

local function refresh(k)
    local b = btns[k]
    if not b then return end
    local on = C[k]
    b.Text = labels[k]..": "..(on and "ON" or "OFF")
    b.BackgroundColor3 = on and GREEN or GRAY
end

local function toggle(k)
    C[k] = not C[k]
    if C[k] then starts[k]() else stops[k]() end
    refresh(k)
    if k=="fly" and flyBtns then flyBtns.Visible = C.fly end
end

run.Heartbeat:Connect(function()
    if C.esp then espLoop() end
    if C.autogun then autoGunLoop() end
    if C.autoweapon then autoWeaponLoop() end
end)

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "MM2_GUI"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = game:GetService("CoreGui")

local icon = Instance.new("ImageButton")
icon.Size = UDim2.new(0,56,0,56)
icon.Position = UDim2.new(0,20,0,200)
icon.BackgroundColor3 = Color3.fromRGB(25,25,40)
icon.Image = IMG
icon.ScaleType = Enum.ScaleType.Fit
icon.Active = true
icon.Parent = screenGui
Instance.new("UICorner",icon).CornerRadius = UDim.new(0,14)
local iconStroke = Instance.new("UIStroke",icon)
iconStroke.Color = PURPLE
iconStroke.Thickness = 3
iconStroke.Transparency = 0.1

local menu = Instance.new("Frame")
menu.Size = UDim2.new(0,170,0,300)
menu.Position = UDim2.new(0,90,0,200)
menu.BackgroundColor3 = Color3.fromRGB(20,20,35)
menu.BackgroundTransparency = 0.4
menu.Visible = false
menu.Active = true
menu.Parent = screenGui
Instance.new("UICorner",menu).CornerRadius = UDim.new(0,12)
local menuStroke = Instance.new("UIStroke",menu)
menuStroke.Color = PURPLE
menuStroke.Thickness = 3
menuStroke.Transparency = 0.1

local menuBg = Instance.new("ImageLabel",menu)
menuBg.Size = UDim2.new(1,0,1,0)
menuBg.BackgroundTransparency = 1
menuBg.Image = IMG
menuBg.ImageTransparency = 0.75
menuBg.ScaleType = Enum.ScaleType.Crop
menuBg.ZIndex = 0
Instance.new("UICorner",menuBg).CornerRadius = UDim.new(0,12)

local content = Instance.new("Frame",menu)
content.Size = UDim2.new(1,0,1,0)
content.BackgroundTransparency = 1
content.ZIndex = 2
local layout = Instance.new("UIListLayout",content)
layout.Padding = UDim.new(0,5)
layout.SortOrder = Enum.SortOrder.LayoutOrder

local title = Instance.new("TextLabel",content)
title.Size = UDim2.new(1,0,0,30)
title.BackgroundTransparency = 1
title.Text = "MM2 MOBILE"
title.TextColor3 = PURPLE
title.Font = Enum.Font.GothamBold
title.TextSize = 16
title.LayoutOrder = 1
title.Parent = content

local function mkBtn(txt,ord)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(1,-10,0,28)
    b.BackgroundColor3 = GRAY
    b.Text = txt
    b.TextColor3 = Color3.new(1,1,1)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 12
    b.LayoutOrder = ord
    b.Parent = content
    Instance.new("UICorner",b).CornerRadius = UDim.new(0,7)
    return b
end

local ord = 2
for _,k in ipairs({"esp","autogun","autoweapon","fly","noclip"}) do
    local b = mkBtn(labels[k]..": OFF", ord)
    btns[k] = b
    b.MouseButton1Click:Connect(function() toggle(k) end)
    ord = ord + 1
end

local sliderFrame = Instance.new("Frame",content)
sliderFrame.Size = UDim2.new(1,-10,0,45)
sliderFrame.BackgroundColor3 = Color3.fromRGB(35,35,55)
sliderFrame.LayoutOrder = ord
sliderFrame.Parent = content
Instance.new("UICorner",sliderFrame).CornerRadius = UDim.new(0,7)

local sliderLabel = Instance.new("TextLabel",sliderFrame)
sliderLabel.Size = UDim2.new(1,0,0,18)
sliderLabel.Position = UDim2.new(0,0,0,2)
sliderLabel.BackgroundTransparency = 1
sliderLabel.Text = "SPEED: 80"
sliderLabel.TextColor3 = Color3.new(1,1,1)
sliderLabel.Font = Enum.Font.GothamBold
sliderLabel.TextSize = 12

local sliderBar = Instance.new("Frame",sliderFrame)
sliderBar.Size = UDim2.new(1,-12,0,10)
sliderBar.Position = UDim2.new(0,6,0,24)
sliderBar.BackgroundColor3 = Color3.fromRGB(50,50,70)
Instance.new("UICorner",sliderBar).CornerRadius = UDim.new(0,5)

local sliderFill = Instance.new("Frame",sliderBar)
sliderFill.Size = UDim2.new((80-10)/(500-10),0,1,0)
sliderFill.BackgroundColor3 = PURPLE
Instance.new("UICorner",sliderFill).CornerRadius = UDim.new(0,5)

local draggingSlider = false
local function updateSlider(pos)
    local rel = sliderBar:AbsoluteToLocalPoint(pos)
    local pct = math.clamp(rel.X / sliderBar.AbsoluteSize.X, 0, 1)
    local spd = math.floor(10 + pct * (500 - 10))
    C.speed = spd
    sliderFill.Size = UDim2.new(pct, 0, 1, 0)
    sliderLabel.Text = "SPEED: " .. spd
end

sliderBar.InputBegan:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseButton1 then
        draggingSlider = true; updateSlider(inp.Position)
    end
end)
uis.InputChanged:Connect(function(inp)
    if draggingSlider and (inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseMovement) then
        updateSlider(inp.Position)
    end
end)
uis.InputEnded:Connect(function(inp)
    if inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseButton1 then
        draggingSlider = false
    end
end)

flyBtns = Instance.new("Frame")
flyBtns.Size = UDim2.new(0,180,0,180)
flyBtns.Position = UDim2.new(0.04, 0, 0.55, 0)
flyBtns.BackgroundTransparency = 1
flyBtns.Visible = false
flyBtns.ZIndex = 100
flyBtns.Parent = screenGui

local function mkFlyBtn(txt, pos, key, color)
    local b = Instance.new("TextButton")
    b.Size = UDim2.new(0,54,0,54)
    b.Position = pos
    b.BackgroundColor3 = color
    b.BackgroundTransparency = 0.45
    b.Text = txt
    b.TextColor3 = Color3.new(1,1,1)
    b.Font = Enum.Font.GothamBold
    b.TextSize = 20
    b.ZIndex = 100
    b.Parent = flyBtns
    Instance.new("UICorner",b).CornerRadius = UDim.new(0,10)
    local s = Instance.new("UIStroke",b)
    s.Color = color; s.Thickness = 2; s.Transparency = 0.2
    b.InputBegan:Connect(function(inp)
        if inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseButton1 then
            flyDir[key] = true; b.BackgroundTransparency = 0.15
        end
    end)
    b.InputEnded:Connect(function(inp)
        if inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseButton1 then
            flyDir[key] = false; b.BackgroundTransparency = 0.45
        end
    end)
end

mkFlyBtn("W", UDim2.new(0,63,0,0), "w", Color3.fromRGB(255,50,50))
mkFlyBtn("A", UDim2.new(0,0,0,63), "a", Color3.fromRGB(50,255,50))
mkFlyBtn("S", UDim2.new(0,63,0,126), "s", Color3.fromRGB(50,100,255))
mkFlyBtn("D", UDim2.new(0,126,0,63), "d", Color3.fromRGB(255,255,50))

local isDragging, tapStartPos, dragStart, startPos = false, nil, nil, nil
icon.InputBegan:Connect(function(inp)
    if inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseButton1 then
        tapStartPos = inp.Position; isDragging = false; dragStart = inp.Position; startPos = icon.Position
    end
end)
icon.InputChanged:Connect(function(inp)
    if (inp.UserInputType==Enum.UserInputType.Touch or inp.UserInputType==Enum.UserInputType.MouseMovement) and tapStartPos then
        if (inp.Position - tapStartPos).Magnitude > 10 then isDragging = true end
        if isDragging then
            local delta = inp.Position - dragStart
            icon.Position = UDim2.new(0, startPos.X.Offset+delta.X, 0, startPos.Y.Offset+d
