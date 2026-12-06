-- Crée les RemoteEvents/RemoteFunctions dans ReplicatedStorage.Remotes.
-- Sync   : serveur -> client, état complet du joueur
-- Notify : serveur -> client, notification texte
-- Fx     : serveur -> client, effets (gain d'argent, montée de palier...)
-- Request: client -> serveur, actions du joueur (toujours validées côté serveur)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = {}

local folder = Instance.new("Folder")
folder.Name = "Remotes"

local function make(class, name)
	local remote = Instance.new(class)
	remote.Name = name
	remote.Parent = folder
	return remote
end

Net.Sync = make("RemoteEvent", "Sync")
Net.Notify = make("RemoteEvent", "Notify")
Net.Fx = make("RemoteEvent", "Fx")
Net.Request = make("RemoteFunction", "Request")
folder.Parent = ReplicatedStorage

-- kind : "info" | "success" | "warning" | "reward" | "rare"
function Net.notify(player: Player, text: string, kind: string?)
	Net.Notify:FireClient(player, text, kind or "info")
end

function Net.notifyAll(text: string, kind: string?)
	Net.Notify:FireAllClients(text, kind or "info")
end

function Net.fx(player: Player, kind: string, payload)
	Net.Fx:FireClient(player, kind, payload)
end

function Net.fxAll(kind: string, payload)
	Net.Fx:FireAllClients(kind, payload)
end

return Net
