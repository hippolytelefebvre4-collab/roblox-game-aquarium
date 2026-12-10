# Tester les effets (prise, impact du flotteur, socles)

À faire dans Roblox Studio (Play), en filmant chaque séquence. Durées et réglages : `GameConfig.Effects` et `GameConfig.Rods`.
Au démarrage, `SelfCheck` vérifie déjà les durées de prise (Output : « GameConfig cohérent. »).

## Préparation

- `src/shared/Config/Dev.luau` : `FastBite = true`, `StartCoins = 20000000` (pour acheter toutes les cannes).
- Rareté du prochain poisson : **Maj + 1 à 6** en jeu (1 = Commun … 6 = Mythique), ou `ForceRarity = "Epic"` dans Dev.
- Pour enchaîner sans jouer le mini-jeu : `workspace:SetAttribute("DevAutoFish", true)` dans la barre de commande.

## Prise, rareté par rareté

| Rareté | Plans attendus | Durée (sans le choix GARDER / VENDRE) |
|---|---|---|
| Commun | aucun changement de caméra ; petite éclaboussure, saut, carte qui pop | ≈ 0,8 s |
| Peu commun | idem + halo vert et bulles brillantes | ≈ 1 s |
| Rare | Plan 3 (0,6 s), Retour (0,6 s), carte ; flash bleu modéré | ≈ 1,5 s |
| Épique | Plan 2 (0,8), Plan 3 (0,5), Plan 4 (1), Retour (0,6) ; violet, secousse légère | ≈ 3 s |
| Légendaire | Plan 1 (1,2), Plan 2 (0,8), Plan 3 (0,4), Plan 4 (1,5), Retour (0,6) ; doré, forte secousse, « LÉGENDAIRE ! » | ≈ 4,5 s |
| Mythique | Plan 1 (1,8, l'eau tremble, ciel noir), Plan 2 (0,9), Plan 3 (0,5, double gerbe, 5 ondes), Plan 4 (2,2, tour complet, rayons), Retour (0,6) ; blanc irisé, « MYTHIQUE ! » | ≈ 6 s |

Pour chaque rareté, vérifier :

1. Les coupes sont nettes (pas de glissement de caméra entre deux plans) et les plans raccourcissent jusqu'au jaillissement.
2. Chaque coupe et le jaillissement ont leur son, au même moment que l'image ; plus fort quand la rareté monte.
3. Dès Rare : un clic ou une touche pendant la séquence l'arrête et affiche la carte.
4. Après GARDER ou VENDRE : caméra derrière le joueur, FOV normal (70), lumière normale. Dans l'Explorer, aucun
   `RevealGrade` sous Lighting et `Lighting.ExposureCompensation` revenu à sa valeur. GARDER : le poisson vole jusqu'au sac.
5. Avec 2 joueurs (Test → Clients and Servers → 2 joueurs) : l'autre joueur voit la gerbe et le flash au moment du
   jaillissement, sans que sa caméra bouge.

## Impact du flotteur, canne par canne

Couches communes : petit flash, gouttes qui retombent (≈ 0,4 s), ondes (≈ 1,2 s), lueur de la couleur de la canne
qui s'éteint, flotteur qui s'enfonce puis remonte avec de petits rebonds (≈ 1 s).

| Canne | Signature |
|---|---|
| Bambou | petites bulles |
| Saule | feuilles vertes qui tombent en tournoyant et se posent sur l'eau |
| Océan | petits poissons lumineux qui s'éparpillent |
| Néon | anneaux nets et lumineux en série, petits arcs électriques |
| Lave | l'eau frémit, bulles qui éclatent en braises |
| Aurore | rubans de lumière qui ondulent sur l'eau |
| Céleste | constellations qui s'allument dans l'eau puis s'effacent |

## Socles de la boutique

La canne flotte, tourne lentement (360° en 10 s), monte et descend avec un léger roulis. Bulles qui montent, reflets
ondulants (caustics) sur le socle ; à partir d'Océan, colonne d'eau avec reflets ; à partir de Lave, anneau extérieur ;
à partir d'Aurore, étoiles au bout de la canne. Chaque socle montre la signature de sa canne (tableau ci-dessus).
La signature ne tourne que si la caméra est à moins de 150 studs.
