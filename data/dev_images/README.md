# Development test images (M1): not demo data

Openly licensed photos from Wikimedia Commons, used **only** to test the AI
inspection prompt during development. They are not Algerian venues, not seed
venues, and must not appear in the demo or the pitch as real evidence. Demo
photos are M6's consented/staged set (DT-02).

| File | Expected AI behaviour (guardrail tested) | Author · License · Source |
|---|---|---|
| `entrance_steps.jpg` | Steps visible (stairs, negative); no ramp claim; request full approach photo + door measurement | David Hambidge · CC BY-SA 2.0 · [Commons](https://commons.wikimedia.org/wiki/File:Entrance_to_Heatherslaw_Mill_Shop_-_geograph.org.uk_-_1555460.jpg) |
| `entrance_ramp.jpg` | Ramp candidate with handrails; **no** gradient/width value; ramp measurement + step-free route requests | BrokenSphere · CC BY-SA 3.0 · [Commons](https://commons.wikimedia.org/wiki/File:SSF_Main_Library_wheelchair_ramp_1.JPG) |
| `cafe_entrance.jpg` | Door visible, width null; sign "access to the rear" → step-free uncertain, ask for the alternative entrance | Bob Harvey · CC BY-SA 2.0 · [Commons](https://commons.wikimedia.org/wiki/File:The_cafe_entrance_-_geograph.org.uk_-_6859218.jpg) |
| `wc_grab_bars.jpg` | Grab bars visible but narrow cubicle → accessible_wc uncertain (grab bars ≠ usable WC); composite request | EMsmile · CC BY-SA 4.0 · [Commons](https://commons.wikimedia.org/wiki/File:Public_toilet_with_grab_bars_(ambulant_toilet).jpg) |

Images are 1024–1280 px thumbnails served by Commons. `manifest.json` holds
the same attribution in machine-readable form.
