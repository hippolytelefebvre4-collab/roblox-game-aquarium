# Économie

Tout l'équilibrage est dans `src/shared/GameConfig.luau`. La boucle : **pêcher → remplir l'aquarium → gagner des pièces → acheter une meilleure canne**.

## Rareté et chance

Chaque rareté a une cote « 1 sur X » avec la canne de base. La chance de la canne divise X : `p = min(1, chance / X)`.
Les raretés sont tirées de la plus rare à la plus commune (une seule à la fois), donc avec une chance ≥ 4 il n'y a plus de Communs.
`SelfCheck` (Studio) tire 100 000 lancers par canne et vérifie l'écart aux cotes attendues.

| Rareté | Bambou ×1 | Saule ×1,3 | Océan ×1,8 | Néon ×2,5 | Lave ×3,5 | Aurore ×5 | Céleste ×8 |
|---|---|---|---|---|---|---|---|
| Peu commun | 1/4 | 1/3 | 1/3 | 1/2 | 1/2 | 1/2 | 1/2 |
| Rare | 1/15 | 1/12 | 1/9 | 1/6 | 1/5 | 1/3 | 1/2 |
| Épique | 1/75 | 1/58 | 1/42 | 1/30 | 1/22 | 1/15 | 1/10 |
| Légendaire | 1/500 | 1/385 | 1/278 | 1/200 | 1/143 | 1/100 | 1/63 |
| Mythique | 1/5 000 | 1/3 846 | 1/2 778 | 1/2 000 | 1/1 429 | 1/1 000 | 1/625 |

(Mesuré sur 100 000 lancers. La carte affiche la cote de l'**espèce** : celle de la rareté × le nombre d'espèces de cette rareté.)

## Poissons

18 espèces (5 Communs, 4 Peu communs, 3 Rares, 3 Épiques, 2 Légendaires, 1 Mythique). Le poids est tiré entre un min et un max,
penché vers les petits poids (`WeightSkew`). Valeur et revenu sont multipliés par un facteur de poids de ×0,6 (plus léger) à ×1,8 (plus lourd).

| Rareté | Valeur de vente | Revenu dans l'aquarium |
|---|---|---|
| Commun | 10 – 26 | 0,5 – 1,2 /s |
| Peu commun | 70 – 120 | 5 – 8 /s |
| Rare | 450 – 650 | 25 – 35 /s |
| Épique | 3 000 – 4 500 | 120 – 180 /s |
| Légendaire | 30 000 – 40 000 | 900 – 1 200 /s |
| Mythique | 400 000 | 10 000 /s |

## Aquarium

Un aquarium par joueur (8 parcelles). Le revenu total = somme des revenus des poissons placés × multiplicateur du niveau.
Hors ligne : 50 % du revenu, 8 h maximum.

| Niveau | Places | Revenu | Prix |
|---|---|---|---|
| 1 | 5 | ×1 | — |
| 2 | 8 | ×1,25 | 500 |
| 3 | 12 | ×1,5 | 3 000 |
| 4 | 16 | ×2 | 15 000 |
| 5 | 22 | ×2,5 | 75 000 |
| 6 | 30 | ×3 | 300 000 |
| 7 | 40 | ×4 | 1 500 000 |
| 8 | 50 | ×5 | 6 000 000 |

## Cannes

| Canne | Prix | Chance | Attente de touche |
|---|---|---|---|
| Bambou | offerte | ×1 | ×1 (3 – 8 s) |
| Saule | 750 | ×1,3 | ×0,9 |
| Océan | 6 000 | ×1,8 | ×0,8 |
| Néon | 40 000 | ×2,5 | ×0,7 |
| Lave | 250 000 | ×3,5 | ×0,6 |
| Aurore | 1 500 000 | ×5 | ×0,5 |
| Céleste | 10 000 000 | ×8 | ×0,4 |

## Progression attendue

- **Premières minutes** : Communs et Peu communs ; un Peu commun placé rapporte autant que 6 à 10 Communs.
  L'aquarium niveau 2 (500) et la Canne de Saule (750) s'achètent en quelques minutes.
- **Première heure** : quelques Rares (≈ 30 /s chacun) remplissent l'aquarium ; Océan puis Néon.
- **Long terme** : chaque palier de canne coûte ≈ 6 fois le précédent, chaque niveau d'aquarium ≈ 4 à 5 fois.
  Un Légendaire (≈ 1 000 /s) change l'échelle de la partie ; le Mythique est le trophée.

Inventaire : 100 poissons maximum ; au-delà, la prise est vendue automatiquement (la carte le dit).
