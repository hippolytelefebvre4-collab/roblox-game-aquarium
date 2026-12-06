-- Dernier état reçu du serveur + envoi des demandes.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")

local State = {
	data = nil,
	meta = nil,
	offset = 0, -- écart entre l'heure serveur et l'heure locale
	changed = Instance.new("BindableEvent"),
	remotes = Remotes,
}

Remotes:WaitForChild("Sync").OnClientEvent:Connect(function(data, meta)
	State.data = data
	State.meta = meta
	State.offset = meta.serverTime - os.time()
	State.changed:Fire()
end)

-- Heure serveur (en secondes) pour les minuteurs.
function State.now(): number
	return os.time() + State.offset
end

function State.request(action: string, arg: any?)
	local ok, response = pcall(function()
		return Remotes:WaitForChild("Request"):InvokeServer(action, arg)
	end)
	if not ok or type(response) ~= "table" then
		return { ok = false }
	end
	return response
end

return State
