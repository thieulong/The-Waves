# The Waves world layout

Coordinates are in metres. +Y is up and y=0 is normal sea level. The room still faces +X at spawn. +Z is inland along the corrected highway, and −Z is the principal ocean and incoming-crest axis. The request referred to both left and right for the ocean-side view. The established left glazing remains the primary crest view. Both side views gain more city context.

| Feature | Shared world location |
| --- | --- |
| Studio | X and Z each −3 to +3. Carpet y=33.00, ceiling y=36.00. Glazing at +X, +Z and −Z. Solid wall at −X |
| Glazing | 33.08–35.92 m, 2.84 m clear opening |
| Spawn | (0.22, 33.91, −1.26) at body centre, looking +X. Standing eye is about 1.60 m above the carpet |
| Opposite residential district | White and off-white 8–25 storey towers. First prominent towers at XZ (43, −14), (45, 10) and (64, 35) |
| Main highway | North/south in game coordinates along Z, x=18, y=2.65, z=−38 to +452, roughly 22 m across. Three lanes on each side of the median |
| Ocean view foreground | Low blocks and planted promenade west of x≈−16. Mid-rise east shoreline development around x=45–130, z=−55 to −110 |
| Harbour bridge | Western view from (−137, 9.5, −108) to (−43, 9.5, −196) |
| Distant skyline | East group centred near XZ (116, −374), west edge group around (−174, −269). Keep the −Z sight corridor open |
| Older commercial district | West of the river, principally x=−169 to −104. Shophouse rows around z=−10, +13 and +36. Older apartment slabs extend inland along z≈+66 to +122 |
| Secondary streets | Western streets follow x≈−123 and −151. Local cross streets and highway access ramps tie the inland blocks to the main corridor. Roads at z≈+89 and +191 reach the raised carriageway on ramps |
| River and crossings | Open to the harbour at z≈−25. The banks at x=−102 and −80 extend to z=+300. Quay paths follow both banks. Road bridges cross at z=+63 and +161 |
| East port | Long shore and port road around x≈+128 to +172, z≈−90 to −330. Three small quays project west at z=−163, −202 and −241 |
| West headland | Causeway and shoreline around x≈−147, z≈−234 to −20, linking the western foreground to the headland |
| Future ship mooring | East bank near XZ (−83, 22), upstream of the river mouth and before the first road crossing. Reserved quay and berth |
| Incoming direction | Default wave travels from the open ocean at −Z toward +Z. The left-facing view retains clear water between the headlands |
| Future rooftop reservation | White residential/inland district near XZ (127, 105) |

The apartment preset sets a 40 m reference crest, 33.93 m surge, 65 s hold and 120 s recession. Still-surge coverage above the 33.08 m sill is 0.85 m or 29.9% of the opening. It uses the same event evaluator as the laboratory's 24/17 m crest and surge preset.

The foreground uses planted low blocks and promenades. The cross-harbour bridge, port, shophouses and intermediate towers form the middle distance. Office towers and haze establish the far skyline. The reference photograph informed these depth bands and varying roof heights. The fictional geography and cloudy late-afternoon lighting follow The Waves design.

See the [near-district top-down capture](../reports-local/m04/18-top-down-layout.png). +X is right and +Z is down. The overhead evidence camera suppresses atmospheric haze to expose the road pattern.

```mermaid
flowchart TB
    subgraph ocean ["−Z · Open sea"]
        crest["Incoming crest"]
        west["West office skyline"]
        east["East office skyline"]
    end
    subgraph coast ["Harbour and shoreline"]
        headland["West headland and harbour bridge"]
        approach["Open crest corridor"]
        port["East port and quays"]
    end
    subgraph city ["City · west to east"]
        shops["Older commercial district"]
        river["River mouth and east-bank berth"]
        studio["Level-11 studio"]
        road["Six-lane highway"]
        towers["White residential towers"]
    end
    subgraph inland ["+Z · Inland"]
        crossings["River crossings at z=+63 and +161"]
        extension["Highway to z=+452"]
        roof["Future roof near (127, 105)"]
    end
    crest --> approach --> studio
    west --- headland --- shops
    east --- port --- towers
    approach --- river
    shops --- river --- studio --- road --- towers
    river --- crossings
    road --- extension
    towers --- roof
```
