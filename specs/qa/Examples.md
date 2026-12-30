# M12 example review

30 December 2026 UTC · English · macOS 27.3.1 · Apple silicon

All 60 [topics](../Topics.md) passed the [example checks](../Examples.md). The original [illustrations](../Artwork.md) include 12 cutouts and 48 individual drawings made with Core Graphics. The suite covers 2,579 branches, 405 pictures, 356 markers, 36 scheduled tasks and 152 slides in 18 decks. Branch counts range from 18 to 82, with a median of 44. All five Economics exercises include editable worksheets.

The reading pass covered the contact sheet, the 60 individual renderings at reading size and the revised versions after layout and text corrections. Reviewed the central illustration, purpose, ordering, wording, legibility, visible lines, note and task badges, contrast and clipping in each. The final pass retained 59 byte-identical map images. Rechecked the changed count in the Society section. Catalog tests also checked the text alternatives, bounds, color and separation of labels, illustrations and paths.

## Reproduce the checks

Run `swift run --package-path Packages/MindaKit -c release minda-check --examples /tmp/example-proofs` with an unused destination on a Mac. This writes the contact sheet, CSV index and a 376 × 244 thumbnail, large PNG, native copy, IMX and one-page PDF for each row. For each document the checker opens the native package, compares it with the source, adds a branch and checks persistence. A local IMX reread compares all titles and picture counts and checks that images resolve. The editor tests separately cover cancellation, insertion, undo and saving a fresh copy of every entry. Windows interoperability remains unverified.

An additional print check used Poppler's pdfinfo and pdftoppm at 144 dpi. All 60 exports had one A4 page, no encryption or JavaScript, clear white outer margins and matching map paper. The print column compares the distribution of ink in the page image and the large screen proof. Exclude margins and footer, center and scale the two renderings in map units, then count pixels more than 36 values from the paper in any RGB channel on a 66 × 66 grid spanning ±1,550 units. Normalize both histograms and sum the square roots of products of corresponding bins. Require more than 0.95. The minimum was 0.99761 and the median 0.99935. Scale-adjusted ink ratios ranged from 0.96881 to 1.09009 against an allowed range of 0.82–1.30. This measures coarse placement and density. The separate [import checks](../VisualFidelity.md) compare legacy detail and color.

## Review ledger

Levels count edges from the central idea. Tasks and slides show counts in that order. Each row uses the stable source key in the English recipe.

### Education

| Example | Composition | Branches / levels | Pictures | Tasks / slides | Print | Reading check |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| Test an AI tutor (`tutor`) | wings | 49 / 3 | 7 | 0 / 8 | 0.9993 | The pencil, target and green tick separate the attempt from the worked answer of 12. |
| Words we share (`voices`) | talk | 21 / 2 | 5 | 0 / 0 | 0.9995 | Speech bubbles and the reply envelope distinguish listening from returning a copy to the speaker. |
| Follow the shadow (`eclipse`) | orbit | 49 / 3 | 7 | 0 / 8 | 0.9992 | Dark sky, visible gold and mint type, distinct eclipse track and model limits. |
| Check a viral photo (`evidence`) | columns | 32 / 3 | 6 | 0 / 0 | 0.9994 | The photo and comparison steps are distinct from publication choices. Separated the first turns beside the title. |
| Flower visitors (`visitors`) | petals | 46 / 3 | 6 | 0 / 0 | 0.9995 | The bee and flower lead to two timed plots. The worked counts total ten and eight. |

### Business

| Example | Composition | Branches / levels | Pictures | Tasks / slides | Print | Reading check |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| A second life for lamps (`repair`) | cards | 55 / 3 | 7 | 0 / 8 | 0.9992 | Lamp repair tickets, review and return steps fit the six illustrated panels. |
| Harvest box co-op (`harvest`) | ribbon | 47 / 3 | 7 | 0 / 0 | 0.9994 | Crates and orders connect the box contents to a split of 16 pickups and eight deliveries. |
| A human handoff (`desk`) | talk | 26 / 2 | 6 | 0 / 0 | 0.9997 | The headset and message make the handoff clear. The uncertainty prompt remains a live callout. |
| A delayed shipment (`freight`) | sequence | 49 / 3 | 7 | 0 / 8 | 0.9977 | Outlined steps retain a readable count of 24 on hand, ten reserved, 14 available. |
| An artisan walk (`walk`) | petals | 34 / 3 | 6 | 0 / 0 | 0.9997 | Two studio visits, access checks and costs lead to an oval review question. |

### Science

| Example | Composition | Branches / levels | Pictures | Tasks / slides | Print | Reading check |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| Around the Moon (`lunar`) | orbit | 50 / 3 | 7 | 0 / 8 | 0.9995 | Spacecraft and dates read together. The flight record and four crew names occupy the left column. |
| A map of galaxies (`cosmos`) | orbit | 43 / 3 | 7 | 0 / 8 | 0.9994 | Paired points and the telescope lead into the distinction between projected and physical separation. |
| A moving glacier (`ice`) | ribbon | 34 / 3 | 6 | 0 / 0 | 0.9997 | The glacier image anchors a distinction between ice motion and front position. |
| Shells and seawater (`shells`) | wings | 38 / 3 | 7 | 0 / 0 | 0.9995 | The broken edge and pH questions are separate from other possible causes of wear. |
| A cooler roof (`cooling`) | columns | 37 / 3 | 6 | 0 / 0 | 0.9992 | The two roof tiles lead to sample differences of six and four degrees, with the limit on interpretation boxed. |

### Technology

| Example | Composition | Branches / levels | Pictures | Tasks / slides | Print | Reading check |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| Parked power (`grid`) | sequence | 59 / 3 | 8 | 0 / 9 | 0.9978 | A parked car and the meter link the rules to one hour at two kilowatts. The result is two kilowatt-hours. |
| Will it clear the door? (`robot`) | cards | 27 / 3 | 6 | 0 / 0 | 0.9997 | Three frames follow the robot through the doorway in order. A boxed prompt captures an error. |
| Signal from orbit (`signal`) | orbit | 40 / 3 | 7 | 0 / 0 | 0.9992 | Space-link illustration, uncertainty and comparison plan stay distinct against navy. |
| A modular phone (`phone`) | cards | 35 / 3 | 6 | 0 / 0 | 0.9994 | Exploded phone drawing, two repair options and wider support questions lead to a decision. |
| Where the watts go (`power`) | columns | 82 / 4 | 9 | 0 / 10 | 0.9979 | The server illustration sits between the load and supply columns. Peak power and energy totals use distinct units. |

### Environment

| Example | Composition | Branches / levels | Pictures | Tasks / slides | Print | Reading check |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| The grazing commons (`commons`) | petals | 49 / 3 | 7 | 0 / 8 | 0.9991 | Mountain pastures and water access lead to a review of crossings that different groups can use. |
| Shade at three (`shade`) | cards | 40 / 3 | 6 | 0 / 0 | 0.9994 | A bench beneath a tree introduces a comparison of two waiting places at a chosen hour. |
| Beyond the shore (`highseas`) | orbit | 46 / 3 | 7 | 0 / 8 | 0.9996 | Whale records and gaps in observation precede the choice between offshore shapes. |
| A river of wrappers (`river`) | ribbon | 35 / 3 | 6 | 0 / 0 | 0.9992 | Follow the wrapper from the stall to the river. Mark observed and inferred paths separately. |
| Who gets the water? (`rain`) | wings | 46 / 3 | 7 | 0 / 0 | 0.9993 | Two families’ outward, wait and return times sum to the illustrated 55 and 60 minutes. |

### Health

| Example | Composition | Branches / levels | Pictures | Tasks / slides | Print | Reading check |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| Room at the table (`club`) | cards | 46 / 3 | 7 | 0 / 0 | 0.9993 | The dinner setting introduces invitation, arrival and return. Guests can pass or ask in private. |
| Read a health headline (`claims`) | columns | 41 / 3 | 7 | 0 / 8 | 0.9993 | Study size and a one-point gap are separate from causal questions on the right. |
| An age-friendly block (`streets`) | talk | 32 / 3 | 6 | 0 / 0 | 0.9996 | The trolley and bench tie access checks to an outward and return journey. |
| A better shift change (`shift`) | sequence | 32 / 3 | 6 | 0 / 0 | 0.9985 | The two badges and clock mark the handover. The last column includes time and follow-up questions. |
| A city on two wheels (`cycle`) | petals | 33 / 3 | 6 | 0 / 0 | 0.9997 | Child seat, handcycle and loaded basket inform a rack test. The group can add another rider. |

### Personal development

| Example | Composition | Branches / levels | Pictures | Tasks / slides | Print | Reading check |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| Proof of a skill (`portfolio`) | cards | 50 / 3 | 7 | 0 / 8 | 0.9993 | The folder and illustrated panels distinguish the author’s contribution from help drafting the text. |
| A month of jazz (`practice`) | ribbon | 40 / 3 | 6 | 0 / 0 | 0.9995 | Four numbered branches match the four weeks around the saxophone. Listening follows the exchange. |
| A quieter evening (`boundaries`) | orbit | 34 / 3 | 6 | 0 / 0 | 0.9995 | The muted phone introduces a shared trial with exceptions and access to devices. |
| First day as a mentor (`mentor`) | talk | 37 / 3 | 6 | 0 / 0 | 0.9992 | The chairs and speech bubble introduce a first conversation with clear roles and next steps. |
| Try a new trade (`pivot`) | wings | 49 / 3 | 7 | 0 / 0 | 0.9997 | The signpost leads into two Saturday experiments. The last branch includes staying in the current job. |

### Project management

| Example | Composition | Branches / levels | Pictures | Tasks / slides | Print | Reading check |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| Solar on the school roof (`sun`) | wings | 65 / 3 | 9 | 8 / 10 | 0.9990 | Solar panels, a classroom display and handover have clear roles. All eight dated tasks carry two indicators. |
| The alert rehearsal (`drill`) | sequence | 51 / 3 | 8 | 7 / 0 | 0.9976 | The radio and correction cards describe a closed practice session. The printed roles and revision branches are visible. |
| An open football day (`field`) | petals | 59 / 3 | 9 | 8 / 0 | 0.9990 | The pitch, quiet space, go-ahead decision and review have separate headings around the football. |
| Save the local tapes (`archive`) | cards | 55 / 3 | 8 | 7 / 9 | 0.9992 | The tape and archive copy stay distinct from permissions. The selection and welcome labels are adjacent but legible. |
| The empty-bin trial (`canteen`) | columns | 45 / 3 | 7 | 6 / 0 | 0.9987 | Four weeks separate baseline and trial. The rates fall from twelve to eight in a hundred. |

### Creative work

| Example | Composition | Branches / levels | Pictures | Tasks / slides | Print | Reading check |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| The last ferry (`film`) | ribbon | 60 / 3 | 8 | 0 / 9 | 0.9987 | The ferry and reel introduce the shot list. Keep the red scarf in both story and continuity branches. |
| Post office in the clouds (`game`) | talk | 43 / 3 | 7 | 0 / 0 | 0.9988 | Three numbered moves and a route choice explain the island mail game before the playtest. |
| A market in stereo (`sound`) | wings | 34 / 3 | 6 | 0 / 0 | 0.9995 | The recorder and market lead to a 45-second cut comprising ten, twenty and fifteen seconds. |
| Four seasons on a wall (`mural`) | petals | 46 / 3 | 7 | 0 / 0 | 0.9994 | The brush and wall signal a shared mural. The two view directions lead to the scale test. |
| The traveling stage (`stage`) | cards | 45 / 3 | 7 | 0 / 0 | 0.9993 | The stage and caption cards support a show lasting four, twelve and four minutes in sequence. |

### Economics

| Example | Composition | Branches / levels | Pictures | Tasks / slides | Print | Reading check |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| The price of a cup (`coffee`) | petals | 45 / 3 | 7 | 0 / 8 | 0.9994 | Cup and beans introduce a 50-cup yield. The two balances of 35 and 25 agree with the branch arithmetic. |
| Why does gold move? (`gold`) | orbit | 38 / 3 | 6 | 0 / 0 | 0.9990 | Gold scales accompany a rate example with 240, 256 and a final 268 after the added cost. |
| Rent and the commute (`rent`) | columns | 46 / 3 | 7 | 0 / 0 | 0.9994 | Homes and bus introduce monthly figures of 850 and 920. The time comparison uses twenty days. |
| A transfer across borders (`remit`) | wings | 42 / 3 | 7 | 0 / 0 | 0.9994 | The two purses cue a recipient comparison. The collection charge reverses which quote pays more. |
| The weekly basket (`basket`) | ribbon | 41 / 3 | 6 | 0 / 0 | 0.9995 | Groceries and a worksheet show the rise from 13 to 15, about 15.4 percent. |

### Society

| Example | Composition | Branches / levels | Pictures | Tasks / slides | Print | Reading check |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| Election night desk (`report`) | columns | 58 / 3 | 8 | 0 / 9 | 0.9988 | The ballot box marks a fictional count. Rejoined the split thousands label and checked the change from 1,000 to 937. |
| A form for everyone (`access`) | sequence | 47 / 3 | 7 | 0 / 0 | 0.9982 | The clipboard and form controls separate input, error recovery and a participant decision. |
| Who owns the story? (`memory`) | ribbon | 33 / 3 | 6 | 0 / 0 | 0.9994 | A photo and speech bubbles connect consent, the edit, credit choice and a later change of mind. |
| A volunteer language desk (`welcome`) | talk | 43 / 3 | 7 | 0 / 0 | 0.9992 | The counter bell introduces language choices. The shift adds up to two hours with time to open and close. |
| After the winter games (`stadium`) | cards | 45 / 3 | 7 | 0 / 8 | 0.9996 | Three venue options follow the stadium illustration. Shared usage and a one-season test precede the final review. |

### Lifestyle

| Example | Composition | Branches / levels | Pictures | Tasks / slides | Print | Reading check |
| --- | --- | ---: | ---: | ---: | ---: | --- |
| An overnight train (`rail`) | ribbon | 57 / 3 | 8 | 0 / 0 | 0.9991 | Departure at 21:40 and arrival at 07:10 next day give the stated nine and a half hours. |
| One bag, three dinners (`supper`) | petals | 35 / 3 | 6 | 0 / 0 | 0.9996 | Three meals account for two leeks and three potatoes, with a shopping review after dinner. |
| The clothes exchange (`wardrobe`) | cards | 45 / 3 | 7 | 0 / 0 | 0.9994 | The two jackets lead to sorting, accessible space, three guests and a plan for unclaimed items. |
| Cup final at home (`watch`) | talk | 20 / 2 | 5 | 0 / 0 | 0.9998 | TV, captions and a quiet room leave a clear choice for guests as well as a departure plan. |
| A village sketch walk (`village`) | wings | 18 / 2 | 5 | 0 / 0 | 0.9997 | The sketchbook opens three page prompts. The finished walk includes a place, date and sound. |
