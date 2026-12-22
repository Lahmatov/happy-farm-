# Готовые промты: 40 картинок по порядку

> **Устарело (22.12.2026).** Графика перерисована в 3D, см. [`tools/sprites/README.md`](../../tools/sprites/README.md). Набор теперь
> другой: 56 файлов, у декора новые холсты, у каждой культуры свой `bubble_<культура>`. Правила про
> ромб и слои ниже верны, но список файлов и размеры берите из `tools/sprites/README.md`.

Собрано из `docs/ART_BRIEF.md` (он главный: при расхождении прав он). Каждый блок ниже можно целиком
скопировать в генератор. Идти сверху вниз: следующие картинки ссылаются на уже готовые.

К каждому запросу прикладывать то, что указано в строке «Приложить». Негативный промт один на все картинки:

```
photorealistic, dark, grim, thick black outlines, flat vector, blurry, noisy, jpeg artifacts, text, letters, numbers, logo, watermark, signature, frame, border, background scene, ground plane larger than the tile, multiple objects, cropped, fisheye, top-down orthographic view, side-on view, inconsistent light direction, real brand or character likeness
```

## A. Земля

### 1. `soil_dry.png` — Сухая вскопанная грядка

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон `art-template-tile.png`.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: A thick isometric slab of freshly tilled farm soil, rich warm brown, five parallel furrows with soft rounded ridges and darker grooves, crumbly clumps, a few tiny pebbles, side faces showing layered earth, tiny grass blades poking along the rim. Dry look.

Geometry: isometric 2:1 tile on a square canvas. The top face is a diamond centred at 50% x and 68.75% y of the canvas, 96.9% of canvas width and 48.4% of canvas height, with 10/128 of canvas height of visible side faces below; edges must be straight so neighbouring tiles join with no gaps. Match the attached template image exactly.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 2. `soil_wet.png` — Политая грядка

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон + готовый `soil_dry`.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: The same tilled soil slab as soil_dry but freshly watered: darker chocolate brown, moist glossy sheen, tiny water droplets and small glints, deeper furrow shadows. Same furrow layout as the attached soil_dry.

Geometry: isometric 2:1 tile on a square canvas. The top face is a diamond centred at 50% x and 68.75% y of the canvas, 96.9% of canvas width and 48.4% of canvas height, with 10/128 of canvas height of visible side faces below; edges must be straight so neighbouring tiles join with no gaps. Match the attached template image exactly.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 3. `soil_locked.png` — Закрытая грядка (трава)

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: An isometric slab overgrown with lush green grass instead of soil: tufts, clover, a few small white daisies and dandelions, two small grey stones. Slightly muted so it reads as unavailable. No signs, no text.

Geometry: isometric 2:1 tile on a square canvas. The top face is a diamond centred at 50% x and 68.75% y of the canvas, 96.9% of canvas width and 48.4% of canvas height, with 9/128 of canvas height of visible side faces below; edges must be straight so neighbouring tiles join with no gaps. Match the attached template image exactly.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 4. `soil_next.png` — Следующая грядка к покупке

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон + готовый `soil_locked`.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: The same grass slab as the attached soil_locked, plus a small wooden signpost with a golden padlock on the sign, standing near the tile centre, rising above the tile. This marks the next plot the player can buy.

Geometry: isometric 2:1 tile on a square canvas. The top face is a diamond centred at 50% x and 68.75% y of the canvas, 96.9% of canvas width and 48.4% of canvas height, with 9/128 of canvas height of visible side faces below; edges must be straight so neighbouring tiles join with no gaps. Match the attached template image exactly.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

## B. Культуры

### 5. `crop_radish_0.png` — Редис, стадия 0

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: Plump radishes: broad ruffled green leaves; when ripe, big round glossy crimson-red radish tops with white tips pushing out of the ground. Growth stage 0 of 3 (just sprouted): 2-3 tiny leaves at each planting spot, nothing else.

Geometry: ONLY the plants, no soil, no tile, no ground. Square canvas. Five plant bases: one at the centre of an isometric diamond (50% x, 68.75% y of the canvas) and four around it at about +-13.5% x and +-6.75% y of the canvas from the centre (a small rectangle, not near the diamond corners). Plants may rise up to the top edge and must stay within the diamond's left and right corners (96.9% of canvas width); transparent background so the plants can be layered over a soil tile.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 6. `crop_radish_1.png` — Редис, стадия 1

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон + готовый `crop_radish_0` (то же растение, только старше).

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: Plump radishes: broad ruffled green leaves; when ripe, big round glossy crimson-red radish tops with white tips pushing out of the ground. Growth stage 1 of 3 (young plants): leaves unfolding, about a third of the final size.

Geometry: ONLY the plants, no soil, no tile, no ground. Square canvas. Five plant bases: one at the centre of an isometric diamond (50% x, 68.75% y of the canvas) and four around it at about +-13.5% x and +-6.75% y of the canvas from the centre (a small rectangle, not near the diamond corners). Plants may rise up to the top edge and must stay within the diamond's left and right corners (96.9% of canvas width); transparent background so the plants can be layered over a soil tile.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 7. `crop_radish_2.png` — Редис, стадия 2

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон + готовый `crop_radish_1` (то же растение, только старше).

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: Plump radishes: broad ruffled green leaves; when ripe, big round glossy crimson-red radish tops with white tips pushing out of the ground. Growth stage 2 of 3 (almost grown): full foliage, no fruit yet or only small green unripe fruit.

Geometry: ONLY the plants, no soil, no tile, no ground. Square canvas. Five plant bases: one at the centre of an isometric diamond (50% x, 68.75% y of the canvas) and four around it at about +-13.5% x and +-6.75% y of the canvas from the centre (a small rectangle, not near the diamond corners). Plants may rise up to the top edge and must stay within the diamond's left and right corners (96.9% of canvas width); transparent background so the plants can be layered over a soil tile.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 8. `crop_radish_3.png` — Редис, стадия 3 (спелая)

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон + готовый `crop_radish_2` (то же растение, только старше).

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: Plump radishes: broad ruffled green leaves; when ripe, big round glossy crimson-red radish tops with white tips pushing out of the ground. Growth stage 3 of 3 (RIPE, ready to harvest): the biggest, brightest, glossiest fruit; must stand out at a glance from stage 2.

Geometry: ONLY the plants, no soil, no tile, no ground. Square canvas. Five plant bases: one at the centre of an isometric diamond (50% x, 68.75% y of the canvas) and four around it at about +-13.5% x and +-6.75% y of the canvas from the centre (a small rectangle, not near the diamond corners). Plants may rise up to the top edge and must stay within the diamond's left and right corners (96.9% of canvas width); transparent background so the plants can be layered over a soil tile.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 9. `crop_wheat_0.png` — Пшеница, стадия 0

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: Tufts of wheat: slender stalks changing from fresh green to golden; when ripe, heavy golden ears with visible grains, gently bowed. Growth stage 0 of 3 (just sprouted): 2-3 tiny leaves at each planting spot, nothing else.

Geometry: ONLY the plants, no soil, no tile, no ground. Square canvas. Five plant bases: one at the centre of an isometric diamond (50% x, 68.75% y of the canvas) and four around it at about +-13.5% x and +-6.75% y of the canvas from the centre (a small rectangle, not near the diamond corners). Plants may rise up to the top edge and must stay within the diamond's left and right corners (96.9% of canvas width); transparent background so the plants can be layered over a soil tile.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 10. `crop_wheat_1.png` — Пшеница, стадия 1

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон + готовый `crop_wheat_0` (то же растение, только старше).

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: Tufts of wheat: slender stalks changing from fresh green to golden; when ripe, heavy golden ears with visible grains, gently bowed. Growth stage 1 of 3 (young plants): leaves unfolding, about a third of the final size.

Geometry: ONLY the plants, no soil, no tile, no ground. Square canvas. Five plant bases: one at the centre of an isometric diamond (50% x, 68.75% y of the canvas) and four around it at about +-13.5% x and +-6.75% y of the canvas from the centre (a small rectangle, not near the diamond corners). Plants may rise up to the top edge and must stay within the diamond's left and right corners (96.9% of canvas width); transparent background so the plants can be layered over a soil tile.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 11. `crop_wheat_2.png` — Пшеница, стадия 2

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон + готовый `crop_wheat_1` (то же растение, только старше).

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: Tufts of wheat: slender stalks changing from fresh green to golden; when ripe, heavy golden ears with visible grains, gently bowed. Growth stage 2 of 3 (almost grown): full foliage, no fruit yet or only small green unripe fruit.

Geometry: ONLY the plants, no soil, no tile, no ground. Square canvas. Five plant bases: one at the centre of an isometric diamond (50% x, 68.75% y of the canvas) and four around it at about +-13.5% x and +-6.75% y of the canvas from the centre (a small rectangle, not near the diamond corners). Plants may rise up to the top edge and must stay within the diamond's left and right corners (96.9% of canvas width); transparent background so the plants can be layered over a soil tile.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 12. `crop_wheat_3.png` — Пшеница, стадия 3 (спелая)

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон + готовый `crop_wheat_2` (то же растение, только старше).

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: Tufts of wheat: slender stalks changing from fresh green to golden; when ripe, heavy golden ears with visible grains, gently bowed. Growth stage 3 of 3 (RIPE, ready to harvest): the biggest, brightest, glossiest fruit; must stand out at a glance from stage 2.

Geometry: ONLY the plants, no soil, no tile, no ground. Square canvas. Five plant bases: one at the centre of an isometric diamond (50% x, 68.75% y of the canvas) and four around it at about +-13.5% x and +-6.75% y of the canvas from the centre (a small rectangle, not near the diamond corners). Plants may rise up to the top edge and must stay within the diamond's left and right corners (96.9% of canvas width); transparent background so the plants can be layered over a soil tile.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 13. `crop_carrot_0.png` — Морковь, стадия 0

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: Carrots: tall feathery fine-cut green fronds; when ripe, fat glossy orange carrot crowns bulging out of the soil. Growth stage 0 of 3 (just sprouted): 2-3 tiny leaves at each planting spot, nothing else.

Geometry: ONLY the plants, no soil, no tile, no ground. Square canvas. Five plant bases: one at the centre of an isometric diamond (50% x, 68.75% y of the canvas) and four around it at about +-13.5% x and +-6.75% y of the canvas from the centre (a small rectangle, not near the diamond corners). Plants may rise up to the top edge and must stay within the diamond's left and right corners (96.9% of canvas width); transparent background so the plants can be layered over a soil tile.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 14. `crop_carrot_1.png` — Морковь, стадия 1

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон + готовый `crop_carrot_0` (то же растение, только старше).

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: Carrots: tall feathery fine-cut green fronds; when ripe, fat glossy orange carrot crowns bulging out of the soil. Growth stage 1 of 3 (young plants): leaves unfolding, about a third of the final size.

Geometry: ONLY the plants, no soil, no tile, no ground. Square canvas. Five plant bases: one at the centre of an isometric diamond (50% x, 68.75% y of the canvas) and four around it at about +-13.5% x and +-6.75% y of the canvas from the centre (a small rectangle, not near the diamond corners). Plants may rise up to the top edge and must stay within the diamond's left and right corners (96.9% of canvas width); transparent background so the plants can be layered over a soil tile.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 15. `crop_carrot_2.png` — Морковь, стадия 2

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон + готовый `crop_carrot_1` (то же растение, только старше).

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: Carrots: tall feathery fine-cut green fronds; when ripe, fat glossy orange carrot crowns bulging out of the soil. Growth stage 2 of 3 (almost grown): full foliage, no fruit yet or only small green unripe fruit.

Geometry: ONLY the plants, no soil, no tile, no ground. Square canvas. Five plant bases: one at the centre of an isometric diamond (50% x, 68.75% y of the canvas) and four around it at about +-13.5% x and +-6.75% y of the canvas from the centre (a small rectangle, not near the diamond corners). Plants may rise up to the top edge and must stay within the diamond's left and right corners (96.9% of canvas width); transparent background so the plants can be layered over a soil tile.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 16. `crop_carrot_3.png` — Морковь, стадия 3 (спелая)

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон + готовый `crop_carrot_2` (то же растение, только старше).

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: Carrots: tall feathery fine-cut green fronds; when ripe, fat glossy orange carrot crowns bulging out of the soil. Growth stage 3 of 3 (RIPE, ready to harvest): the biggest, brightest, glossiest fruit; must stand out at a glance from stage 2.

Geometry: ONLY the plants, no soil, no tile, no ground. Square canvas. Five plant bases: one at the centre of an isometric diamond (50% x, 68.75% y of the canvas) and four around it at about +-13.5% x and +-6.75% y of the canvas from the centre (a small rectangle, not near the diamond corners). Plants may rise up to the top edge and must stay within the diamond's left and right corners (96.9% of canvas width); transparent background so the plants can be layered over a soil tile.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 17. `crop_strawberry_0.png` — Клубника, стадия 0

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: Strawberry bushes: trefoil serrated leaves; at stage 2 covered in small white five-petal flowers; when ripe, many plump glossy red strawberries with yellow seeds and green caps. Growth stage 0 of 3 (just sprouted): 2-3 tiny leaves at each planting spot, nothing else.

Geometry: ONLY the plants, no soil, no tile, no ground. Square canvas. Five plant bases: one at the centre of an isometric diamond (50% x, 68.75% y of the canvas) and four around it at about +-13.5% x and +-6.75% y of the canvas from the centre (a small rectangle, not near the diamond corners). Plants may rise up to the top edge and must stay within the diamond's left and right corners (96.9% of canvas width); transparent background so the plants can be layered over a soil tile.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 18. `crop_strawberry_1.png` — Клубника, стадия 1

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон + готовый `crop_strawberry_0` (то же растение, только старше).

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: Strawberry bushes: trefoil serrated leaves; at stage 2 covered in small white five-petal flowers; when ripe, many plump glossy red strawberries with yellow seeds and green caps. Growth stage 1 of 3 (young plants): leaves unfolding, about a third of the final size.

Geometry: ONLY the plants, no soil, no tile, no ground. Square canvas. Five plant bases: one at the centre of an isometric diamond (50% x, 68.75% y of the canvas) and four around it at about +-13.5% x and +-6.75% y of the canvas from the centre (a small rectangle, not near the diamond corners). Plants may rise up to the top edge and must stay within the diamond's left and right corners (96.9% of canvas width); transparent background so the plants can be layered over a soil tile.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 19. `crop_strawberry_2.png` — Клубника, стадия 2

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон + готовый `crop_strawberry_1` (то же растение, только старше).

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: Strawberry bushes: trefoil serrated leaves; at stage 2 covered in small white five-petal flowers; when ripe, many plump glossy red strawberries with yellow seeds and green caps. Growth stage 2 of 3 (almost grown): full foliage, no fruit yet or only small green unripe fruit.

Geometry: ONLY the plants, no soil, no tile, no ground. Square canvas. Five plant bases: one at the centre of an isometric diamond (50% x, 68.75% y of the canvas) and four around it at about +-13.5% x and +-6.75% y of the canvas from the centre (a small rectangle, not near the diamond corners). Plants may rise up to the top edge and must stay within the diamond's left and right corners (96.9% of canvas width); transparent background so the plants can be layered over a soil tile.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 20. `crop_strawberry_3.png` — Клубника, стадия 3 (спелая)

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон + готовый `crop_strawberry_2` (то же растение, только старше).

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: Strawberry bushes: trefoil serrated leaves; at stage 2 covered in small white five-petal flowers; when ripe, many plump glossy red strawberries with yellow seeds and green caps. Growth stage 3 of 3 (RIPE, ready to harvest): the biggest, brightest, glossiest fruit; must stand out at a glance from stage 2.

Geometry: ONLY the plants, no soil, no tile, no ground. Square canvas. Five plant bases: one at the centre of an isometric diamond (50% x, 68.75% y of the canvas) and four around it at about +-13.5% x and +-6.75% y of the canvas from the centre (a small rectangle, not near the diamond corners). Plants may rise up to the top edge and must stay within the diamond's left and right corners (96.9% of canvas width); transparent background so the plants can be layered over a soil tile.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 21. `crop_corn_0.png` — Кукуруза, стадия 0

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: Corn plants: tall sturdy stalks with long arching leaves; when ripe, large golden-yellow cobs wrapped in green husks with silky tassels, clearly visible (do not hide the cobs behind leaves). Growth stage 0 of 3 (just sprouted): 2-3 tiny leaves at each planting spot, nothing else.

Geometry: ONLY the plants, no soil, no tile, no ground. Square canvas. Three plant bases spread across an isometric diamond centred at 50% x, 68.75% y of the canvas: at about (54% x, 62% y), (62% x, 76% y) and (32% x, 68% y). Plants may rise up to the top edge and must stay within the diamond's left and right corners (96.9% of canvas width); transparent background so the plants can be layered over a soil tile.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 22. `crop_corn_1.png` — Кукуруза, стадия 1

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон + готовый `crop_corn_0` (то же растение, только старше).

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: Corn plants: tall sturdy stalks with long arching leaves; when ripe, large golden-yellow cobs wrapped in green husks with silky tassels, clearly visible (do not hide the cobs behind leaves). Growth stage 1 of 3 (young plants): leaves unfolding, about a third of the final size.

Geometry: ONLY the plants, no soil, no tile, no ground. Square canvas. Three plant bases spread across an isometric diamond centred at 50% x, 68.75% y of the canvas: at about (54% x, 62% y), (62% x, 76% y) and (32% x, 68% y). Plants may rise up to the top edge and must stay within the diamond's left and right corners (96.9% of canvas width); transparent background so the plants can be layered over a soil tile.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 23. `crop_corn_2.png` — Кукуруза, стадия 2

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон + готовый `crop_corn_1` (то же растение, только старше).

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: Corn plants: tall sturdy stalks with long arching leaves; when ripe, large golden-yellow cobs wrapped in green husks with silky tassels, clearly visible (do not hide the cobs behind leaves). Growth stage 2 of 3 (almost grown): full foliage, no fruit yet or only small green unripe fruit.

Geometry: ONLY the plants, no soil, no tile, no ground. Square canvas. Three plant bases spread across an isometric diamond centred at 50% x, 68.75% y of the canvas: at about (54% x, 62% y), (62% x, 76% y) and (32% x, 68% y). Plants may rise up to the top edge and must stay within the diamond's left and right corners (96.9% of canvas width); transparent background so the plants can be layered over a soil tile.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 24. `crop_corn_3.png` — Кукуруза, стадия 3 (спелая)

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон + готовый `crop_corn_2` (то же растение, только старше).

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: Corn plants: tall sturdy stalks with long arching leaves; when ripe, large golden-yellow cobs wrapped in green husks with silky tassels, clearly visible (do not hide the cobs behind leaves). Growth stage 3 of 3 (RIPE, ready to harvest): the biggest, brightest, glossiest fruit; must stand out at a glance from stage 2.

Geometry: ONLY the plants, no soil, no tile, no ground. Square canvas. Three plant bases spread across an isometric diamond centred at 50% x, 68.75% y of the canvas: at about (54% x, 62% y), (62% x, 76% y) and (32% x, 68% y). Plants may rise up to the top edge and must stay within the diamond's left and right corners (96.9% of canvas width); transparent background so the plants can be layered over a soil tile.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

## C. Загон и животные

### 25. `pen.png` — Загон

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: An isometric farm pen: a golden straw-bedded floor tile with scattered straw and a few feeding details, a charming wooden post-and-rail fence only along the two BACK edges (upper-left and upper-right edges of the diamond), the front two edges open. Slab sides visible.

Geometry: isometric 2:1 tile on a square canvas. The top face is a diamond centred at 50% x and 68.75% y of the canvas, 96.9% of canvas width and 48.4% of canvas height, with 10/128 of canvas height of visible side faces below; edges must be straight so neighbouring tiles join with no gaps. Match the attached template image exactly.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 26. `animal_chicken.png` — Курица

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: A cute plump white hen with a red comb and wattle, orange beak and legs, soft feathers, standing, facing left (towards the lower left), full body.

Geometry: ONLY the animal, no pen, no straw, no ground. Square canvas; the animal stands on an isometric diamond centred at 50% x and 68.75% y; feet around 75% of canvas height; the animal is about 55-67% of canvas width including its outline (hen smallest, cow largest); transparent background.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 27. `animal_sheep.png` — Овца

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон + готовая `animal_chicken` (для масштаба).

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: A cute fluffy sheep with thick cloud-like cream-white wool and a dark soft face and legs, standing, facing left (towards the lower left), full body. Larger than the hen, smaller than the cow.

Geometry: ONLY the animal, no pen, no straw, no ground. Square canvas; the animal stands on an isometric diamond centred at 50% x and 68.75% y; feet around 75% of canvas height; the animal is about 55-67% of canvas width including its outline (hen smallest, cow largest); transparent background.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 28. `animal_cow.png` — Корова

Размер файла: **512x512** px, PNG с прозрачным фоном. Приложить: шаблон + готовая `animal_sheep` (для масштаба).

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: A cute dairy cow with black-and-white patches, pink muzzle, small horns, a bell on a collar, standing, facing left (towards the lower left), full body. The largest of the three animals.

Geometry: ONLY the animal, no pen, no straw, no ground. Square canvas; the animal stands on an isometric diamond centred at 50% x and 68.75% y; feet around 75% of canvas height; the animal is about 55-67% of canvas width including its outline (hen smallest, cow largest); transparent background.

Output: one PNG, 512x512 pixels, fully transparent background, no cropping or trimming of the canvas.
```

## D. Облачка, значки, эффекты

### 29. `bubble_crop.png` — Облачко «урожай готов»

Размер файла: **256x256** px, PNG с прозрачным фоном. Приложить: —.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: A round speech-bubble icon with a small tail at the bottom, white glossy, containing a small green sprout with two leaves. Means "ready to harvest".

Geometry: square canvas, the subject centred and filling about 90% of it, transparent background.

Output: one PNG, 256x256 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 30. `bubble_egg.png` — Облачко «яйца»

Размер файла: **256x256** px, PNG с прозрачным фоном. Приложить: готовое `bubble_crop`.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: The same bubble style as the attached bubble_crop, containing a cream egg with a soft highlight.

Geometry: square canvas, the subject centred and filling about 90% of it, transparent background.

Output: one PNG, 256x256 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 31. `bubble_wool.png` — Облачко «шерсть»

Размер файла: **256x256** px, PNG с прозрачным фоном. Приложить: готовое `bubble_crop`.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: The same bubble style as the attached bubble_crop, containing a pink ball of yarn.

Geometry: square canvas, the subject centred and filling about 90% of it, transparent background.

Output: one PNG, 256x256 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 32. `bubble_milk.png` — Облачко «молоко»

Размер файла: **256x256** px, PNG с прозрачным фоном. Приложить: готовое `bubble_crop`.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: The same bubble style as the attached bubble_crop, containing a milk bottle with a blue cap.

Geometry: square canvas, the subject centred and filling about 90% of it, transparent background.

Output: one PNG, 256x256 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 33. `icon_coin.png` — Монета

Размер файла: **256x256** px, PNG с прозрачным фоном. Приложить: —.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: A shiny gold coin, embossed rim, a star emblem in the middle, strong highlight, clean silhouette that reads at 20 px.

Geometry: square canvas, the subject centred and filling about 90% of it, transparent background.

Output: one PNG, 256x256 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 34. `icon_star.png` — Звезда уровня

Размер файла: **256x256** px, PNG с прозрачным фоном. Приложить: —.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: A glossy green five-point rounded star used as the level badge, with a bright highlight; the middle must stay plain and free of detail (a level number is drawn over it).

Geometry: square canvas, the subject centred and filling about 90% of it, transparent background.

Output: one PNG, 256x256 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 35. `fx_sparkle.png` — Блеск

Размер файла: **256x256** px, PNG с прозрачным фоном. Приложить: —.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: A four-point soft golden-white sparkle with a small second sparkle, glowing.

Geometry: square canvas, the subject centred and filling about 90% of it, transparent background.

Output: one PNG, 256x256 pixels, fully transparent background, no cropping or trimming of the canvas.
```

## E. Декор

### 36. `decor_tree.png` — Яблоня

Размер файла: **512x640** px, PNG с прозрачным фоном. Приложить: —.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: A lush round apple tree with a thick trunk, layered rich green foliage with warm highlights, ripe red apples, soft ground shadow.

Geometry: canvas with proportions 4:5 (width:height), transparent background; the point where the object touches the ground is at 50% x, 91% y of the canvas; the object fills the canvas without being cropped.

Output: one PNG, 512x640 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 37. `decor_bush.png` — Куст

Размер файла: **320x240** px, PNG с прозрачным фоном. Приложить: —.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: A plump flowering bush with small pink, yellow and white flowers, soft shadow.

Geometry: canvas with proportions 4:3 (width:height), transparent background; the point where the object touches the ground is at 50% x, 83% y of the canvas; the object fills the canvas without being cropped.

Output: one PNG, 320x240 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 38. `decor_flowers.png` — Цветы

Размер файла: **264x224** px, PNG с прозрачным фоном. Приложить: —.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: A small patch of mixed wildflowers (pink, yellow, white, orange) with leaves.

Geometry: canvas with proportions 33:28 (width:height), transparent background; the point where the object touches the ground is at 50% x, 93% y of the canvas; the object fills the canvas without being cropped.

Output: one PNG, 264x224 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 39. `decor_tuft.png` — Пучок травы

Размер файла: **144x104** px, PNG с прозрачным фоном. Приложить: —.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: A small tuft of fresh grass blades, 3-5 blades, soft. Tiny and simple: it is drawn many times.

Geometry: canvas with proportions 18:13 (width:height), transparent background, the tuft fills the canvas.

Output: one PNG, 144x104 pixels, fully transparent background, no cropping or trimming of the canvas.
```

### 40. `decor_barn.png` — Амбар

Размер файла: **720x640** px, PNG с прозрачным фоном. Приложить: —.

```
Lush, plump, juicy casual farm game art, 2.5D isometric (2:1 dimetric, camera about 30 degrees above the ground), soft 3D-rendered cartoon look, chubby rounded shapes, bright saturated but harmonious colours, rich fresh greens with warm yellow-green highlights, glossy specular highlights on fruit and leaves, soft ambient occlusion, soft cast shadow to the lower right (light from the upper left), thin darker-tone outline in the same hue family (not black), generous charming detail, cheerful and cozy, premium mobile game quality, clean cutout on a fully transparent background, single subject, no text, no watermark, no border, no frame.

Subject: A charming red wooden barn, isometric, with a white-trimmed door and a small window, hay visible, warm light, soft shadow.

Geometry: canvas with proportions 9:8 (width:height), transparent background; the point where the object touches the ground is at 50% x, 94% y of the canvas; the object fills the canvas without being cropped.

Output: one PNG, 720x640 pixels, fully transparent background, no cropping or trimming of the canvas.
```
