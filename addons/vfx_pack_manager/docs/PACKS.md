# Паки и группы

Всего: **318 эффектов**, **20 паков**.

| Пак | Всего | Characters | Level / World | Nature | Global / Impact |
|---|---:|---:|---:|---:|---:|
| Binbun Beam | 1 | 1 | 0 | 0 | 0 |
| Binbun Loot | 12 | 6 | 6 | 0 | 0 |
| Bubbles | 14 | 13 | 0 | 1 | 0 |
| Distortion | 13 | 0 | 0 | 0 | 13 |
| Easy Impact Frames | 2 | 0 | 0 | 0 | 2 |
| Easy Shockwaves | 90 | 0 | 90 | 0 | 0 |
| Emberset | 5 | 1 | 1 | 2 | 1 |
| Free Blood | 60 | 0 | 60 | 0 | 0 |
| Free Fire | 15 | 0 | 6 | 9 | 0 |
| REEBOO Status Effects | 3 | 3 | 0 | 0 | 0 |
| REEBOO Stylized VFX | 3 | 3 | 0 | 0 | 0 |
| Shield | 1 | 1 | 0 | 0 | 0 |
| Stylized Fire | 39 | 0 | 0 | 39 | 0 |
| Tentacles | 15 | 8 | 7 | 0 | 0 |
| Tornado | 1 | 0 | 0 | 1 | 0 |
| Trails | 10 | 10 | 0 | 0 | 0 |
| Ultimate Lightning | 12 | 5 | 0 | 3 | 4 |
| Wind | 15 | 0 | 0 | 15 | 0 |
| Zap | 7 | 7 | 0 | 0 | 0 |
| **Итого** | **318** | **58** | **170** | **70** | **20** |

`Vefects Invisible` не включён: в паке нет отдельной сцены эффекта, только материал и демо-сцена.

## Примеры путей

- Shockwave: `res://addons/vfx_pack_manager/packs/vefects/Vefects/Easy Shockwaves VFX/VFX/Shockwaves/Particles/VFX_Shockwave_01_White_1s.tscn`
- Огонь: `res://addons/vfx_pack_manager/packs/vefects/Vefects/Stylized Fire/VFX/Flames/Particles/VFX_Stylized_Fire_01.tscn`
- Щит: `res://addons/vfx_pack_manager/packs/shield/main.tscn`
- Молния: `res://addons/vfx_pack_manager/packs/lightning/vfx_1/lightning/variants/lightning_storm.tscn`
- Пузыри: `res://addons/vfx_pack_manager/packs/vefects/Vefects/Bubbles VFX/VFX/Particles/VFX_Bubbles_Area_01.tscn`
- Loot: `res://addons/vfx_pack_manager/packs/binbun/assets/BinbunVFX/loot_effects/effects/floating/loot_vfx_rare.tscn`
- Торнадо: `res://addons/vfx_pack_manager/packs/tornado/node_3d.tscn`
- След: `res://addons/vfx_pack_manager/packs/vefects/Vefects/Trails VFX/VFX/Particles/VFX_Trail_Fire.tscn`
- Кровь: `res://addons/vfx_pack_manager/packs/vefects/Vefects/Free Blood VFX/VFX/Particles/VFX_Splat_01_Floor.tscn`
- Distortion: `res://addons/vfx_pack_manager/packs/vefects/Vefects/Distortion VFX/VFX/Particles/VFX_Distortion_Flat_01.tscn`

## Полный список

Полный каталог с именами, группами, тегами и путями — `addons/vfx_pack_manager/index.json`.

Поиск по группе/тегу:

```powershell
$idx = Get-Content .\addons\vfx_pack_manager\index.json -Raw | ConvertFrom-Json
$idx.effects | Where-Object { $_.group -eq 'nature' } | Select-Object name, scene
```
