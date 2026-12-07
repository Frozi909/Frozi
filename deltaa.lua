0-- =========================================================
-- Universal: ESP + Fly + NoClip + Fling + Anti-Fling + Desync + Strafe
-- =========================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

local Config = {
    ESP = false, Fly = false, NoClip = false, FlingMode = false,
    AntiFling = false, DesyncMode = false, StrafeMode = false,
    FlySpeed = 80, FlySmoothness = 10, ESPDistance = 1000,
    DesyncSpeed = 1.5, DesyncWidth = 1.0, StrafeSpeed = 45,
}

local FlyAnimId  = "rbxassetid://619543231"
local IdleAnimId = "rbxassetid://616006778"
local MenuIconId = "rbxassetid://124072245683687"
local ESPColor = Color3.fromRGB(160, 32, 240)

local espObjects = {}
local flyConn, antiGrav, flyTrack, idleTrack
local animState = "idle", currentVelocity = Vector3.zero
local zoneMoveZ, zoneMoveX = 0, 0
local zoneContainer, noclipBtnRef = nil, nil

local flingConn, flingSpin, savedPosition, savedRotation, flingReturnTask = nil, nil, nil, nil, nil
local antiFlingConn = nil
local desyncConn, desyncBasePos, desyncTime = nil, nil, 0
local strafeConn = nil

-- ===== ESP =====
local function clearESP()
    for _, obj in pairs(espObjects) do if obj and obj.Parent then obj:Destroy() end end
    espObjects = {}
end

local function updateESP()
    if not Config.ESP then return end
    local lpChar = LocalPlayer.Character
    local lpRoot = lpChar and lpChar:FindFirstChild("HumanoidRootPart")
    if not lpRoot then return end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            local char = plr.Character
            local root = char and char:FindFirstChild("HumanoidRootPart")
            local hum = char and char:FindFirstChild("Humanoid")
            if char and root and hum and hum.Health > 0 then
                local inRange = (root.Position - lpRoot.Position).Magnitude <= Config.ESPDistance
                if inRange then
                    if not espObjects[plr] or not espObjects[plr].Parent then
                        local hl = Instance.new("Highlight")
                        hl.Name = "Universal_ESP"
                        hl.Adornee = char
                        hl.FillColor = ESPColor
                        hl.FillTransparency = 0.55
                        hl.OutlineColor = ESPColor
                        hl.OutlineTransparency = 0
                        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
                        hl.Parent = char
                        espObjects[plr] = hl
                    end
                elseif espObjects[plr] then
                    espObjects[plr]:Destroy()
                    espObjects[plr] = nil
                end
            elseif espObjects[plr] then
                espObjects[plr]:Destroy()
                espObjects[plr] = nil
            end
        end
    end
end

-- ===== FLY =====
local function loadAnim(animator, id, priority)
    local ok, track = pcall(function()
        local anim = Instance.new("Animation")
        anim.AnimationId = id
        return animator:LoadAnimation(anim)
    end)
    if ok and track then
        track.Looped = true
        track.Priority = priority
        return track
    end
    return nil
end

local function setAnimState(state)
    if animState == state then return end
    animState = state
    if state == "fly" then
        if idleTrack and idleTrack.IsPlaying then idleTrack:Stop(0.2) end
        if flyTrack and not flyTrack.IsPlaying then flyTrack:Play(0.2) end
    else
        if flyTrack and flyTrack.IsPlaying then flyTrack:Stop(0.2) end
        if idleTrack and not idleTrack.IsPlaying then idleTrack:Play(0.2) end
    end
end

local function startFly()
    local char = LocalPlayer.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChild("Humanoid")
    if not hrp or not hum then return end
    hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
    hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
    hum:ChangeState(Enum.HumanoidStateType.Running)
    hrp.AssemblyLinearVelocity = Vector3.zero
    antiGrav = Instance.new("BodyForce")
    antiGrav.Force = Vector3.new(0, workspace.Gravity * hrp.AssemblyMass, 0)
    antiGrav.Parent = hrp
    currentVelocity = Vector3.zero
    zoneMoveZ, zoneMoveX = 0, 0
    flyTrack, idleTrack = nil, nil
    local animator = hum:FindFirstChildOfClass("Animator")
    if animator then
        flyTrack  = loadAnim(animator, FlyAnimId,  Enum.AnimationPriority.Action4)
        idleTrack = loadAnim(animator, IdleAnimId, Enum.AnimationPriority.Action4)
    end
    animState = "idle"
    if idleTrack then idleTrack:Play(0.2) end
    flyConn = RunService.RenderStepped:Connect(function(dt)
        if not Config.Fly or not antiGrav then return end
        local c = LocalPlayer.Character
        if not c then return end
        local root = c:FindFirstChild("HumanoidRootPart")
        if not root then return end
        root.AssemblyLinearVelocity = Vector3.zero
        antiGrav.Force = Vector3.new(0, workspace.Gravity * root.AssemblyMass, 0)
        local cam = workspace.CurrentCamera
        local targetVel = Vector3.zero
        if zoneMoveZ ~= 0 or zoneMoveX ~= 0 then
            local look = cam.CFrame.LookVector
            local right = cam.CFrame.RightVector
            local dir = look * zoneMoveZ + right * zoneMoveX
            if dir.Magnitude > 0.01 then targetVel = dir.Unit * Config.FlySpeed end
        end
        if targetVel.Magnitude > 0.1 then setAnimState("fly") else setAnimState("idle") end
        currentVelocity = currentVelocity:Lerp(targetVel, math.clamp(Config.FlySmoothness * dt, 0, 1))
        root.CFrame = root.CFrame + (currentVelocity * dt)
    end)
end

local function stopFly()
    if flyConn then flyConn:Disconnect() flyConn = nil end
    if antiGrav then antiGrav:Destroy() antiGrav = nil end
    if flyTrack and flyTrack.IsPlaying then flyTrack:Stop(0.3) end
    if idleTrack and idleTrack.IsPlaying then idleTrack:Stop(0.3) end
    flyTrack, idleTrack = nil, nil
    currentVelocity = Vector3.zero
    animState = "none"
    zoneMoveZ, zoneMoveX = 0, 0
    local char = LocalPlayer.Character
    if char then
        local hum = char:FindFirstChild("Humanoid")
        if hum then 
            hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
            hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
            hum:ChangeState(Enum.HumanoidStateType.GettingUp)
            hum.WalkSpeed = 16
        end
    end
end

-- ===== FLING =====
local function startFling()
    local char = LocalPlayer.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    savedPosition = hrp.Position
    savedRotation = hrp.CFrame.LookVector
    if flingSpin then flingSpin:Destroy() end
    flingSpin = Instance.new("BodyAngularVelocity")
    flingSpin.AngularVelocity = Vector3.new(999999, 999999, 999999)
    flingSpin.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
    flingSpin.Parent = hrp
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then part.CanCollide = false end
    end
    if flingConn then flingConn:Disconnect() end
    flingConn = RunService.Heartbeat:Connect(function()
        if not Config.FlingMode then return end
        local c = LocalPlayer.Character
        if not c then return end
        local root = c:FindFirstChild("HumanoidRootPart")
        if not root then return end
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer then
                local eChar = plr.Character
                if eChar then
                    local eRoot = eChar:FindFirstChild("HumanoidRootPart")
                    if eRoot and (eRoot.Position - root.Position).Magnitude <= 4 then
                        eRoot.AssemblyLinearVelocity = Vector3.new(0, 1000, 0)
                        local eSpin = Instance.new("BodyAngularVelocity")
                        eSpin.AngularVelocity = Vector3.new(999999, 999999, 999999)
                        eSpin.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
                        eSpin.Parent = eRoot
                        task.delay(2, function() if eSpin then eSpin:Destroy() end end)
                    end
                end
            end
        end
    end)
end

local function stopFling()
    if flingConn then flingConn:Disconnect() flingConn = nil end
    if flingSpin then flingSpin:Destroy() flingSpin = nil end
    if flingReturnTask then task.cancel(flingReturnTask) flingReturnTask = nil end
    local char = LocalPlayer.Character
    if char then
        local hrp = char:FindFirstChild("HumanoidRootPart")
        local hum = char:FindFirstChild("Humanoid")
        if hrp then
            hrp.AssemblyAngularVelocity = Vector3.zero
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.CFrame = CFrame.new(hrp.Position, hrp.Position + Vector3.new(0, 0, -1))
        end
        task.wait(0.25)
        if savedPosition and hrp then
            hrp.AssemblyAngularVelocity = Vector3.zero
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.CFrame = CFrame.new(savedPosition, savedPosition + (savedRotation or Vector3.new(0,0,-1)))
        end
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then part.CanCollide = true end
        end
        if hum then
            hum:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
            hum:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
            hum:ChangeState(Enum.HumanoidStateType.GettingUp)
        end
    end
end

-- ===== ANTI-FLING =====
local function startAntiFling()
    if antiFlingConn then antiFlingConn:Disconnect() end
    antiFlingConn = RunService.Heartbeat:Connect(function()
        if not Config.AntiFling then return end
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LocalPlayer then
                local char = plr.Character
                if char then
                    local hrp = char:FindFirstChild("HumanoidRootPart")
                    if hrp then
                        if hrp.AssemblyAngularVelocity.Magnitude > 100 or hrp.AssemblyLinearVelocity.Magnitude > 500 then
                            for _, part in ipairs(char:GetDescendants()) do
                                if part:IsA("BasePart") then part.CanCollide = false end
                            end
                            hrp.AssemblyAngularVelocity = Vector3.zero
                            hrp.AssemblyLinearVelocity = Vector3.zero
                        end
                    end
                end
            end
        end
    end)
end

local function stopAntiFling()
    if antiFlingConn then antiFlingConn:Disconnect() antiFlingConn = nil end
end

-- ===== DESYNC =====
local function startDesync()
    local char = LocalPlayer.Character
    if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    desyncBasePos = hrp.Position
    desyncTime = 0
    if desyncConn then desyncConn:Disconnect() end
    desyncConn = RunService.Heartbeat:Connect(function(dt)
        if not Config.DesyncMode then return end
        local c = LocalPlayer.Character
        if not c then return end
        local root = c:FindFirstChild("HumanoidRootPart")
        if not root then return end
        desyncTime = desyncTime + dt
        local myVel = root.AssemblyLinearVelocity
        if myVel.Magnitude > 1 then
            desyncBasePos = desyncBasePos + myVel * dt
        end
        local sway = math.sin(desyncTime * Config.DesyncSpeed * math.pi) * Config.DesyncWidth
        local cam = workspace.CurrentCamera
        local right = cam.CFrame.RightVector
        local targetVel = right * sway * 10
        root.AssemblyLinearVelocity = Vector3.new(targetVel.X, 0, targetVel.Z)
    end)
end

local function stopDesync()
    if desyncConn then desyncConn:Disconnect() desyncConn = nil end
    desyncBasePos = nil
    desyncTime = 0
end

-- ===== STRAFE =====
local function startStrafe()
    local char = LocalPlayer.Character
    if not char then return end
    local hum = char:FindFirstChild("Humanoid")
    if not hum then return end
    hum.WalkSpeed = Config.StrafeSpeed
    if strafeConn then strafeConn:Disconnect() end
    strafeConn = RunService.RenderStepped:Connect(function(dt)
        if not Config.StrafeMode then return end
        local c = LocalPlayer.Character
        if not c then return end
        local h = c:FindFirstChild("Humanoid")
        if not h then return end
        local root = c:FindFirstChild("HumanoidRootPart")
        if not root then return end
        local moveDir = h.MoveDirection
        if moveDir.Magnitude > 0.1 then
            local cam = workspace.CurrentCamera
            local right = cam.CFrame.RightVector
            local sideDir = right * (moveDir.X > 0 and 1 or -1)
            if math.abs(moveDir.X) < 0.1 then sideDir = right end
            if math.abs(moveDir.X) > 0.5 then
                root.CFrame = CFrame.lookAt(root.Position, root.Position + sideDir)
            end
        end
    end)
end

local function stopStrafe()
    if strafeConn then strafeConn:Disconnect() strafeConn = nil end
    local char = LocalPlayer.Character
    if char then
        local hum = char:FindFirstChild("Humanoid")
        if hum then
            hum.WalkSpeed = 16
        end
    end
end

-- ===== СЕНСОРНЫЕ ЗОНЫ =====
local function createMoveZones(parentGui)
    if zoneContainer then zoneContainer:Destroy() end
    zoneContainer = Instance.new("Frame")
    zoneContainer.Name = "ZoneFrame"
    zoneContainer.Size = UDim2.new(0, 220, 0, 220)
    zoneContainer.Position = UDim2.new(0, 20, 1, -250)
    zoneContainer.BackgroundTransparency = 1
    zoneContainer.Visible = false
    zoneContainer.ZIndex = 5
    zoneContainer.Parent = parentGui

    local function setupBtn(btn, z, x)
        btn.MouseButton1Down:Connect(function() if z then zoneMoveZ = z end if x then zoneMoveX = x end end)
        btn.MouseButton1Up:Connect(function() if z then zoneMoveZ = 0 end if x then zoneMoveX = 0 end end)
        btn.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch then if z then zoneMoveZ = z end if x then zoneMoveX = x end end end)
        btn.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch then if z then zoneMoveZ = 0 end if x then zoneMoveX = 0 end end end)
    end

    local upBtn = Instance.new("TextButton")
    upBtn.Size = UDim2.new(1, 0, 0.45, 0); upBtn.Position = UDim2.new(0, 0, 0, 0)
    upBtn.BackgroundTransparency = 0.8; upBtn.BackgroundColor3 = Color3.fromRGB(40, 140, 80)
    upBtn.Parent = zoneContainer; setupBtn(upBtn, 1, nil)

    local downBtn = Instance.new("TextButton")
    downBtn.Size = UDim2.new(1, 0, 0.45, 0); downBtn.Position = UDim2.new(0, 0, 0.55, 0)
    downBtn.BackgroundTransparency = 0.8; downBtn.BackgroundColor3 = Color3.fromRGB(200, 60, 60)
    downBtn.Parent = zoneContainer; setupBtn(downBtn, -1, nil)

    local leftBtn = Instance.new("TextButton")
    leftBtn.Size = UDim2.new(0.45, 0, 0.45, 0); leftBtn.Position = UDim2.new(0, 0, 0.275, 0)
    leftBtn.BackgroundTransparency = 0.8; leftBtn.BackgroundColor3 = Color3.fromRGB(60, 60, 140)
    leftBtn.Parent = zoneContainer; setupBtn(leftBtn, nil, -1)

    local rightBtn = Instance.new("TextButton")
    rightBtn.Size = UDim2.new(0.45, 0, 0.45, 0); rightBtn.Position = UDim2.new(0.55, 0, 0.275, 0)
    rightBtn.BackgroundTransparency = 0.8; rightBtn.BackgroundColor3 = Color3.fromRGB(60, 60, 140)
    rightBtn.Parent = zoneContainer; setupBtn(rightBtn, nil, 1)
end

-- ===== GUI =====
local function createGUI()
    local gui = Instance.new("ScreenGui")
    gui.Name = "Universal_MiniGUI"
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 999999
    gui.IgnoreGuiInset = true
    gui.Parent = LocalPlayer:WaitForChild("PlayerGui")

    local toggle = Instance.new("TextButton")
    toggle.Size = UDim2.new(0, 56, 0, 56)
    toggle.Position = UDim2.new(0, 15, 0.5, -28)
    toggle.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
    toggle.Text = ""
    toggle.AutoButtonColor = false
    toggle.Active = true
    toggle.ZIndex = 2
    toggle.Parent = gui
    Instance.new("UICorner", toggle).CornerRadius = UDim.new(0, 16)

    local toggleImg = Instance.new("ImageLabel")
    toggleImg.Size = UDim2.new(1, -6, 1, -6)
    toggleImg.Position = UDim2.new(0, 3, 0, 3)
    toggleImg.BackgroundTransparency = 1
    toggleImg.Image = MenuIconId
    toggleImg.ZIndex = 3
    toggleImg.Parent = toggle
    Instance.new("UICorner", toggleImg).CornerRadius = UDim.new(0, 14)

    local toggleStroke = Instance.new("UIStroke")
    toggleStroke.Color = Color3.fromRGB(160, 32, 240)
    toggleStroke.Thickness = 2
    toggleStroke.Transparency = 0.2
    toggleStroke.Parent = toggle

    local menu = Instance.new("Frame")
    menu.Size = UDim2.new(0, 170, 0, 290)
    menu.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
    menu.BackgroundTransparency = 0.15
    menu.Visible = false
    menu.ZIndex = 2
    menu.Parent = gui
    Instance.new("UICorner", menu).CornerRadius = UDim.new(0, 16)

    local menuBg = Instance.new("ImageLabel")
    menuBg.Name = "Background"
    menuBg.Size = UDim2.new(1, 0, 1, 0)
    menuBg.Position = UDim2.new(0, 0, 0, 0)
    menuBg.BackgroundTransparency = 1
    menuBg.Image = MenuIconId
    menuBg.ScaleType = Enum.ScaleType.Crop
    menuBg.ImageTransparency = 0.75
    menuBg.ZIndex = 2
    menuBg.Parent = menu
    Instance.new("UICorner", menuBg).CornerRadius = UDim.new(0, 16)

    local menuStroke = Instance.new("UIStroke")
    menuStroke.Color = Color3.fromRGB(160, 32, 240)
    menuStroke.Thickness = 2
    menuStroke.Transparency = 0.2
    menuStroke.Parent = menu

    local menuOverlay = Instance.new("Frame")
    menuOverlay.Size = UDim2.new(1, 0, 1, 0)
    menuOverlay.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
    menuOverlay.BackgroundTransparency = 0.5
    menuOverlay.BorderSizePixel = 0
    menuOverlay.ZIndex = 3
    menuOverlay.Parent = menu
    Instance.new("UICorner", menuOverlay).CornerRadius = UDim.new(0, 16)

    local speedLabel = Instance.new("TextLabel")
    speedLabel.Size = UDim2.new(0, 146, 0, 20); speedLabel.Position = UDim2.new(0, 12, 0, 68)
    speedLabel.BackgroundTransparency = 1
    speedLabel.Text = "Speed: " .. tostring(Config.FlySpeed)
    speedLabel.TextColor3 = Color3.new(1, 1, 1)
    speedLabel.TextXAlignment = Enum.TextXAlignment.Left
    speedLabel.TextSize = 12
    speedLabel.Font = Enum.Font.Gotham
    speedLabel.ZIndex = 4; speedLabel.Parent = menu

    local sliderBg = Instance.new("Frame")
    sliderBg.Size = UDim2.new(0, 146, 0, 10); sliderBg.Position = UDim2.new(0, 12, 0, 90)
    sliderBg.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
    sliderBg.ZIndex = 4; sliderBg.Parent = menu
    Instance.new("UICorner", sliderBg).CornerRadius = UDim.new(0, 5)

    local sliderFill = Instance.new("Frame")
    sliderFill.Size = UDim2.new(0.14, 0, 1, 0)
    sliderFill.BackgroundColor3 = Color3.fromRGB(160, 32, 240)
    sliderFill.ZIndex = 5; sliderFill.Parent = sliderBg
    Instance.new("UICorner", sliderFill).CornerRadius = UDim.new(0, 5)

    local sliderKnob = Instance.new("Frame")
    sliderKnob.Size = UDim2.new(0, 16, 0, 16)
    sliderKnob.Position = UDim2.new(0.14, -8, 0.5, -8)
    sliderKnob.BackgroundColor3 = Color3.new(1, 1, 1)
    sliderKnob.ZIndex = 6; sliderKnob.Parent = sliderBg
    Instance.new("UICorner", sliderKnob).CornerRadius = UDim.new(0, 8)

    local draggingSlider = false
    local minSpeed = 10
    local maxSpeed = 500

    local function updateSlider(input)
        local mouseX = input.Position.X
        local slider
        Pos = sliderBg.AbsolutePosition.X
        local sliderSize = sliderBg.AbsoluteSize.X
        
        local percent = math.clamp((mouseX - sliderPos) / sliderSize, 0, 1)
        local newSpeed = math.floor(minSpeed + (maxSpeed - minSpeed) * percent)
        
        Config.FlySpeed = newSpeed
        speedLabel.Text = "Speed: " .. tostring(newSpeed)
        
        sliderFill.Size = UDim2.new(percent, 0, 1, 0)
        sliderKnob.Position = UDim2.new(percent, -8, 0.5, -8)
    end

    sliderBg.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            draggingSlider = true
            updateSlider(input)
        end
    end)

    sliderBg.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            draggingSlider = false
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if draggingSlider and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            updateSlider(input)
        end
    end)

    -- Кнопки
    local espBtn = Instance.new("TextButton")
    espBtn.Size = UDim2.new(0, 146, 0, 25); espBtn.Position = UDim2.new(0, 12, 0, 10)
    espBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 65)
    espBtn.BackgroundTransparency = 0.15
    espBtn.Text = "ESP: OFF"; espBtn.TextColor3 = Color3.new(1, 1, 1)
    espBtn.ZIndex = 4; espBtn.Parent = menu
    Instance.new("UICorner", espBtn).CornerRadius = UDim.new(0, 8)

    local flyBtn = Instance.new("TextButton")
    flyBtn.Size = UDim2.new(0, 146, 0, 25); flyBtn.Position = UDim2.new(0, 12, 0, 40)
    flyBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 65)
    flyBtn.BackgroundTransparency = 0.15
    flyBtn.Text = "Fly: OFF"; flyBtn.TextColor3 = Color3.new(1, 1, 1)
    flyBtn.ZIndex = 4; flyBtn.Parent = menu
    Instance.new("UICorner", flyBtn).CornerRadius = UDim.new(0, 8)

    local noclipBtn = Instance.new("TextButton")
    noclipBtn.Size = UDim2.new(0, 146, 0, 25); noclipBtn.Position = UDim2.new(0, 12, 0, 105)
    noclipBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 65)
    noclipBtn.BackgroundTransparency = 0.15
    noclipBtn.Text = "NoClip: OFF"; noclipBtn.TextColor3 = Color3.new(1, 1, 1)
    noclipBtn.ZIndex = 4; noclipBtn.Parent = menu
    Instance.new("UICorner", noclipBtn).CornerRadius = UDim.new(0, 8)
    noclipBtnRef = noclipBtn

    local flingBtn = Instance.new("TextButton")
    flingBtn.Size = UDim2.new(0, 146, 0, 25); flingBtn.Position = UDim2.new(0, 12, 0, 140)
    flingBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 65)
    flingBtn.BackgroundTransparency = 0.15
    flingBtn.Text = "Fling: OFF"; flingBtn.TextColor3 = Color3.new(1, 1, 1)
    flingBtn.ZIndex = 4; flingBtn.Parent = menu
    Instance.new("UICorner", flingBtn).CornerRadius = UDim.new(0, 8)

    local antiFlingBtn = Instance.new("TextButton")
    antiFlingBtn.Size = UDim2.new(0, 146, 0, 25); antiFlingBtn.Position = UDim2.new(0, 12, 0, 175)
    antiFlingBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 65)
    antiFlingBtn.BackgroundTransparency = 0.15
    antiFlingBtn.Text = "Anti-Fling: OFF"; antiFlingBtn.TextColor3 = Color3.new(1, 1, 1)
    antiFlingBtn.ZIndex = 4; antiFlingBtn.Parent = menu
    Instance.new("UICorner", antiFlingBtn).CornerRadius = UDim.new(0, 8)

    local desyncBtn = Instance.new("TextButton")
    desyncBtn.Size = UDim2.new(0, 146, 0, 25); desyncBtn.Position = UDim2.new(0, 12, 0, 210)
    desyncBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 65)
    desyncBtn.BackgroundTransparency = 0.15
    desyncBtn.Text = "Desync: OFF"; desyncBtn.TextColor3 = Color3.new(1, 1, 1)
    desyncBtn.ZIndex = 4; desyncBtn.Parent = menu
    Instance.new("UICorner", desyncBtn).CornerRadius = UDim.new(0, 8)

    local strafeBtn = Instance.new("TextButton")
    strafeBtn.Size = UDim2.new(0, 146, 0, 25); strafeBtn.Position = UDim2.new(0, 12, 0, 245)
    strafeBtn.BackgroundColor3 = Color3.fromRGB(50, 50, 65)
    strafeBtn.BackgroundTransparency = 0.15
    strafeBtn.Text = "Strafe: OFF"; strafeBtn.TextColor3 = Color3.new(1, 1, 1)
    strafeBtn.ZIndex = 4; strafeBtn.Parent = menu
    Instance.new("UICorner", strafeBtn).CornerRadius = UDim.new(0, 8)

    local open = false
    local function setOpen(s)
        open = s
        menu.Visible = open
        if open then
            local p = toggle.Position
            menu.Position = UDim2.new(p.X.Scale, p.X.Offset + 64, p.Y.Scale, p.Y.Offset - 26)
        end
    end

    local dragging = false
    local dragStart, startPos
    local clickStart = 0

    toggle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = toggle.Position
            clickStart = tick()
        end
    end)

    toggle.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
            if tick() - clickStart < 0.2 and (input.Position - dragStart).Magnitude < 10 then
                setOpen(not open)
            end
        end
    end)

    UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            toggle.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
            if open then
                menu.Position = UDim2.new(toggle.Position.X.Scale, toggle.Position.X.Offset + 64, toggle.Position.Y.Scale, toggle.Position.Y.Offset - 26)
            end
        end
    end)

    espBtn.MouseButton1Click:Connect(function()
        Config.ESP = not Config.ESP
        espBtn.Text = "ESP: " .. (Config.ESP and "ON" or "OFF")
        espBtn.BackgroundColor3 = Config.ESP and Color3.fromRGB(40, 140, 80) or Color3.fromRGB(50, 50, 65)
        if not Config.ESP then clearESP() end
    end)

    flyBtn.MouseButton1Click:Connect(function()
        Config.Fly = not Config.Fly
        flyBtn.Text = "Fly: " .. (Config.Fly and "ON" or "OFF")
        flyBtn.BackgroundColor3 = Config.Fly and Color3.fromRGB(40, 140, 80) or Color3.fromRGB(50, 50, 65)
        if Config.Fly then startFly(); if zoneContainer then zoneContainer.Visible = true end
        else stopFly(); if zoneContainer then zoneContainer.Visible = false end end
    end)

    noclipBtn.MouseButton1Click:Connect(function()
        Config.NoClip = not Config.NoClip
        noclipBtn.Text = "NoClip: " .. (Config.NoClip and "ON" or "OFF")
        noclipBtn.BackgroundColor3 = Config.NoClip and Color3.fromRGB(40, 140, 80) or Color3.fromRGB(50, 50, 65)
    end)

    flingBtn.MouseButton1Click:Connect(function()
        Config.FlingMode = not Config.FlingMode
        flingBtn.Text = "Fling: " .. (Config.FlingMode and "ON" or "OFF")
        flingBtn.BackgroundColor3 = Config.FlingMode and Color3.fromRGB(40, 140, 80) or Color3.fromRGB(50, 50, 65)
        
        if Config.FlingMode then
            startFling()
        else
            stopFling()
        end
    end)

    antiFlingBtn.MouseButton1Click:Connect(function()
        Config.AntiFling = not Config.AntiFling
        antiFlingBtn.Text = "Anti-Fling: " .. (Config.AntiFling and "ON" or "OFF")
        antiFlingBtn.BackgroundColor3 = Config.AntiFling and Color3.fromRGB(40, 140, 80) or Color3.fromRGB(50, 50, 65)
        
        if Config.AntiFling then
            startAntiFling()
        else
            stopAntiFling()
        end
    end)

    desyncBtn.MouseButton1Click:Connect(function()
        Config.DesyncMode = not Config.DesyncMode
        desyncBtn.Text = "Desync: " .. (Config.DesyncMode and "ON" or "OFF")
        desyncBtn.BackgroundColor3 = Config.DesyncMode and Color3.fromRGB(40, 140, 80) or Color3.fromRGB(50, 50, 65)
        
        if Config.DesyncMode then
            startDesync()
        else
            stopDesync()
        end
    end)

    strafeBtn.MouseButton1Click:Connect(function()
        Config.StrafeMode = not Config.StrafeMode
        strafeBtn.Text = "Strafe: " .. (Config.StrafeMode and "ON" or "OFF")
        strafeBtn.BackgroundColor3 = Config.StrafeMode and Color3.fromRGB(40, 140, 80) or Color3.fromRGB(50, 50, 65)
        
        if Config.StrafeMode then
            startStrafe()
        else
            stopStrafe()
        end
    end)

    createMoveZones(gui)
end

createGUI()

RunService.Stepped:Connect(function()
    if Config.ESP then updateESP() end
    
    if Config.NoClip then
        local char = LocalPlayer.Character
        if char then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") and part.CanCollide then
                    part.CanCollide = false
                end
            end
        end
    end
end)

LocalPlayer.CharacterAdded:Connect(function()
    clearESP()
    
    Config.NoClip = false
    if noclipBtnRef then
        noclipBtnRef.Text = "NoClip: OFF"
        noclipBtnRef.BackgroundColor3 = Color3.fromRGB(50, 50, 65)
    end
    
    if Config.Fly then
        stopFly()
        task.wait(0.5)
        if Config.Fly then startFly() end
    end
    
    if Config.FlingMode then
        stopFling()
    end
    
    if Config.DesyncMode then
        stopDesync()
    end
end)
