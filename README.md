# Grow an Aquarium (titre provisoire)

Jeu Roblox cozy : élève des poissons qui grandissent en temps réel, même hors ligne, revends-les, achète de nouveaux œufs.

Tout le jeu est en code (projet [Rojo](https://rojo.space)). Il n'y a aucun fichier `.rbxl` à maintenir.

## Lancer le jeu

1. Installer Rojo (par exemple `rokit add rojo-rbx/rojo`) et le plugin Rojo dans Roblox Studio.
2. Dans ce dossier : `rojo serve`
3. Dans Studio : ouvrir une place vide (Baseplate), puis **Rojo → Connect**.
4. Supprimer la Baseplate d'origine (le jeu crée son sol), puis **Play**.

Pour tester les sauvegardes dans Studio : *Game Settings → Security → Enable Studio Access to API Services*
(la place doit être publiée). Sans ça, le jeu marche mais ne sauvegarde pas.

Réglage conseillé dans *Game Settings* : 6 joueurs maximum par serveur (un aquarium chacun).

## Mise à jour automatique de la place

Chaque push sur `main` ou sur une branche `claude/…` reconstruit le jeu et le **publie directement** sur ta place Roblox
(`.github/workflows/publish.yml`). Dans Studio, il suffit de rouvrir la place pour avoir la dernière version.

Réglage, une seule fois :

1. Dans Studio, ouvrir `GrowAnAquarium.rbxlx` (ou une Baseplate) puis *Fichier → Publier sur Roblox* → **nouvelle expérience**.
2. [create.roblox.com/credentials](https://create.roblox.com/credentials) → **Create API Key** (ou modifier la clé de Car Wash) :
   API System **universe-places** → cette expérience → **Write**. Accepted IP : `0.0.0.0/0`. Copier la clé.
3. Sur GitHub, dans ce dépôt : *Settings → Secrets and variables → Actions* :
   - onglet **Secrets** : `ROBLOX_API_KEY` = la clé ;
   - onglet **Variables** : `UNIVERSE_ID` et `PLACE_ID` (sur create.roblox.com, menu « ⋯ » de l'expérience
     → *Copy Universe ID*, et de la place → *Copy Place ID*).
4. Onglet **Actions** → *Publier sur Roblox* → **Run workflow** pour tester.

Attention : la publication **remplace** la place. Tout ce qui est ajouté à la main dans Studio est écrasé.

## Organisation du code

| Dossier | Contenu |
|---|---|
| `src/shared` → ReplicatedStorage.Shared | `Config` (tout l'équilibrage), `Growth` (croissance calculée depuis des horodatages), `Format` (durées) |
| `src/server` → ServerScriptService.Server | `Game` (joueurs + demandes validées), `PlayerData` (DataStore + verrou de session), `Economy` (pièces), `Tanks` (aquariums attribués / libérés), `Fish` (achat d'œuf, croissance visible, vente), `Net` (remotes), `SelfCheck` (vérifications en Studio) |
| `src/client` → StarterPlayerScripts.Client | `State` (dernier état reçu + envoi des demandes), `Hud` (solde, boutique d'œufs, messages), `FishPanel` (clic sur un poisson : fiche + Vendre) |

Pour rééquilibrer le jeu : `src/shared/Config.luau`.
