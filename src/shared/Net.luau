-- Module réseau centralisé. Les remotes sont déclarés dans Config/Net.
--   Serveur : Net.handle(nom, fonction) ; Net.fire(nom, joueur, ...) ; Net.notify(joueur, texte)
--   Client  : Net.request(nom, ...) -> { ok, reason?, ... } ; Net.on(nom, fonction)
-- Chaque demande passe par un limiteur de fréquence par joueur et par remote.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local NetConfig = require(script.Parent.Config.Net)

local Net = {}

if RunService:IsServer() then
	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for name in NetConfig.Requests do
		local remote = Instance.new("RemoteFunction")
		remote.Name = name
		remote.Parent = folder
	end
	for _, name in NetConfig.Events do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage

	local lastCall = {} -- [Player] = { [nom] = os.clock() }
	Players.PlayerRemoving:Connect(function(player)
		lastCall[player] = nil
	end)

	-- handler(player, ...) -> { ok = bool, reason = texte?, ... }. Il doit valider chaque argument reçu.
	function Net.handle(name: string, handler)
		local gap = assert(NetConfig.Requests[name], "remote inconnu : " .. name)
		folder[name].OnServerInvoke = function(player: Player, ...)
			local calls = lastCall[player] or {}
			lastCall[player] = calls
			local now = os.clock()
			if calls[name] and now - calls[name] < gap then
				return { ok = false, reason = "Doucement !" }
			end
			calls[name] = now
			local ok, result = pcall(handler, player, ...)
			if not ok then
				warn(`[Net] {name} en erreur : {result}`)
				return { ok = false, reason = "Oups, réessaie." }
			end
			return result or { ok = true }
		end
	end

	function Net.fire(name: string, player: Player, ...)
		folder[name]:FireClient(player, ...)
	end

	function Net.fireAll(name: string, ...)
		folder[name]:FireAllClients(...)
	end

	-- kind : "info" | "success" | "warning" | "reward"
	function Net.notify(player: Player, text: string, kind: string?)
		folder.Notify:FireClient(player, text, kind or "info")
	end
else
	local folder = ReplicatedStorage:WaitForChild("Remotes")

	function Net.request(name: string, ...)
		local args = table.pack(...)
		local ok, response = pcall(function()
			return folder:WaitForChild(name):InvokeServer(table.unpack(args, 1, args.n))
		end)
		if not ok or type(response) ~= "table" then
			return { ok = false, reason = "Connexion perdue, réessaie." }
		end
		return response
	end

	function Net.on(name: string, callback)
		return folder:WaitForChild(name).OnClientEvent:Connect(callback)
	end
end

return Net
