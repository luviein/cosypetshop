# Pet Shop project context

The player runs a cozy pet shop and daycare. The shop sells pet products and the daycare accepts pets for care.

## Daycare

- Each bed provides one daycare slot for one pet.
- Each pet arrives with a set number of assigned needs. Possible needs include food, water, play, socializing with other animals, and love or affection.
- Once the player completes all of a pet's assigned needs, that pet's owner arrives one second later to collect them.
- Dogs wag their tails while the player drags them. When cats are added, they should purr during the same interaction.
- Model dogs after recognizable real breeds, using the shop's soft, stylized proportions and palette.

## Design reference

The current shop is the starter layout and will be expandable.

The game takes inspiration from the cozy, hands-on shopkeeping in [Fresh Today: Cozy Supermarket](https://play.google.com/store/apps/details?gl=sg&hl=en&id=com.beekgames.freshtoday).
Use warm cream trim, pastel shelving, and clear product facings to carry that cozy feel into Pet Shop's own visual design.

## Retail stock

Tapping the shelf opens a close-up. Select a product from the bottom strip, then tap an empty or matching row on the shelf itself to add one unit from back stock. Hold the row to keep adding units while there is room and stock. A shelf edge stays blank until a product is placed there, then shows the price and row count. A row holds 12 chew bones or 8 treat packs. A separate stockroom has one crate per product, with no crate capacity limit. Each lid shows the product icon and remaining quantity.

Tapping a price tag opens a keypad showing market value and the draft price's percentage above or below market. Prices apply to the product across all rows. Shoppers complain when an item they pick costs more than 120% of market value.

Each day begins with a prep phase. The player can stock shelves and set prices before tapping Open Shop. Retail shoppers then keep arriving while other customers are in the shop. Retail and daycare share one checkout line.

Give shoppers a few seconds to browse in separate spots before taking products. Keep walking customers spaced apart, including at the doors and checkout.

The initial retail pilot rotates Mina Lim, Omar Aziz, and Irene Dubois. Apply each shopper's basket budget, hard markup limit, and chance of accepting a price above 120% of market. Leave declined products on the shelf. Expand to the rest of the roster after testing the pilot.

## Review PNGs

- Save user-facing review PNGs in the appropriate subfolder of `previews/`. Reuse a stable filename for each view, such as `pawclub-card.png`.
- Every time you generate a review PNG, verify the new render and remove any older PNGs that it supersedes. Remove temporary render copies after the final preview is in place.
- Keep distinct views, device sizes, approved references and game assets. If an outdated PNG is locked, save the new preview under a clear name and report which older file could not be removed.
