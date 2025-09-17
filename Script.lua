-- Coloque este Script no ServerScriptService
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

-- Sua chave OpenAI
local OPENAI_API_KEY = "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"

-- Cria RemoteEvent para enviar destino da IA ao cliente
local moveEvent = ReplicatedStorage:FindFirstChild("IATargetEvent")
if not moveEvent then
    moveEvent = Instance.new("RemoteEvent")
    moveEvent.Name = "IATargetEvent"
    moveEvent.Parent = ReplicatedStorage
end

-- Chama OpenAI para responder chat
local function getAIResponse(message, playerName)
    local url = "https://api.openai.com/v1/chat/completions"
    local data = {
        model = "gpt-3.5-turbo",
        messages = {
            {role = "system", content = "Você está no Roblox, conversando com jogadores."},
            {role = "user", content = playerName .. " disse: " .. message}
        },
        temperature = 0.7
    }

    local success, response = pcall(function()
        return HttpService:RequestAsync({
            Url = url,
            Method = "POST",
            Headers = {
                ["Content-Type"] = "application/json",
                ["Authorization"] = "Bearer " .. OPENAI_API_KEY
            },
            Body = HttpService:JSONEncode(data)
        })
    end)

    if success and response.Success then
        local result = HttpService:JSONDecode(response.Body)
        return result.choices[1].message.content
    else
        return "Não consegui responder 😅"
    end
end

-- Função para gerar destino aleatório
local function gerarDestino(character)
    local hrp = character:FindFirstChild("HumanoidRootPart")
    if not hrp then return nil end
    local offset = Vector3.new(math.random(-20,20),0,math.random(-20,20))
    return hrp.Position + offset
end

-- Verifica se há obstáculo à frente usando Raycast
local function temObstaculoFrente(character)
    local hrp = character:FindFirstChild("HumanoidRootPart")
    if not hrp then return false end

    local rayParams = RaycastParams.new()
    rayParams.FilterType = Enum.RaycastFilterType.Blacklist
    rayParams.FilterDescendantsInstances = {character}

    local origem = hrp.Position
    local direcao = hrp.CFrame.LookVector * 5 -- 5 studs à frente
    local resultado = Workspace:Raycast(origem, direcao, rayParams)

    return resultado ~= nil
end

-- Configura IA para cada jogador
local function setupPlayer(player)
    local IAAtiva = false

    -- Cria GUI
    local playerGui = player:WaitForChild("PlayerGui")
    local gui = Instance.new("ScreenGui", playerGui)
    gui.Name = "IAArrowGui"

    -- Botão de ativar/desativar IA
    local button = Instance.new("TextButton")
    button.Size = UDim2.new(0,120,0,50)
    button.Position = UDim2.new(0,10,0,10)
    button.BackgroundColor3 = Color3.fromRGB(0,150,255)
    button.TextColor3 = Color3.new(1,1,1)
    button.Text = "Ativar IA"
    button.Parent = gui

    -- Seta
    local arrow = Instance.new("ImageLabel")
    arrow.Size = UDim2.new(0,50,0,50)
    arrow.Position = UDim2.new(0.5,-25,0.5,-25)
    arrow.BackgroundTransparency = 1
    arrow.Image = "rbxassetid://6034818371"
    arrow.Visible = false
    arrow.Parent = gui

    -- Alterna IA
    button.MouseButton1Click:Connect(function()
        IAAtiva = not IAAtiva
        button.Text = IAAtiva and "Desativar IA" or "Ativar IA"
        arrow.Visible = IAAtiva
    end)

    -- Conecta chat
    player.Chatted:Connect(function(msg)
        if IAAtiva and msg and msg ~= "" then
            local resposta = getAIResponse(msg, player.Name)
            player:Chat(resposta)
        end
    end)

    -- Loop de movimento da IA
    spawn(function()
        while player.Parent do
            if IAAtiva then
                local character = player.Character
                if character and character:FindFirstChild("HumanoidRootPart") and character:FindFirstChild("Humanoid") then
                    local humanoid = character.Humanoid
                    local destino = gerarDestino(character)

                    if destino then
                        -- Move em direção ao destino, evitando obstáculos
                        local hrp = character.HumanoidRootPart
                        local direction = (destino - hrp.Position).Unit
                        if not temObstaculoFrente(character) then
                            humanoid:MoveTo(destino)
                        end

                        -- Envia destino para atualizar seta
                        moveEvent:FireClient(player, destino)
                    end
                end
            end
            wait(5)
        end
    end)
end

-- Conecta jogadores existentes
for _, p in pairs(Players:GetPlayers()) do
    setupPlayer(p)
end

-- Conecta novos jogadores
Players.PlayerAdded:Connect(function(player)
    setupPlayer(player)
end)

-- LocalScript injetado para atualizar seta
Players.PlayerAdded:Connect(function(player)
    moveEvent.OnClientEvent:Connect(function(destino)
        local character = player.Character
        local camera = Workspace.CurrentCamera
        local arrow = player:WaitForChild("PlayerGui"):FindFirstChild("IAArrowGui") and player.PlayerGui.IAArrowGui:FindFirstChildWhichIsA("ImageLabel")
        if arrow and character and character:FindFirstChild("HumanoidRootPart") then
            local screenPos, onScreen = camera:WorldToViewportPoint(destino)
            arrow.Position = UDim2.new(0, screenPos.X-25, 0, screenPos.Y-25)
        end
    end)
end)
