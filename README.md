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

## Organisation du code

| Dossier | Contenu |
|---|---|
| `src/shared` → ReplicatedStorage.Shared | `Config` (tout l'équilibrage), `Growth` (croissance calculée depuis des horodatages) |
| `src/server` → ServerScriptService.Server | `Game` (joueurs + demandes validées), `PlayerData` (DataStore + verrou de session), `Economy` (pièces), `Tanks` (aquariums attribués / libérés), `Net` (remotes), `SelfCheck` (vérifications en Studio) |
| `src/client` → StarterPlayerScripts.Client | `State` (dernier état reçu + envoi des demandes) |

Pour rééquilibrer le jeu : `src/shared/Config.luau`.
