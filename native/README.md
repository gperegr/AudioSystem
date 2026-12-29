# Audio Lab para Mac

Edição nativa do simulador, escrita em [Godot 4.8](https://godotengine.org). A edição do navegador continua na raiz do repositório e não depende desta pasta.

## Organização

- `extension/`: motor de áudio em C++, com os mesmos filtros, compressores e limites do Web Audio.
- `src/core/`: regras. Aparelhos, cabos, cargas elétricas, Bluetooth, encaixe, histórico e arquivos de projeto. Não desenha nada.
- `src/view/`: a sala, os aparelhos e os cabos, com chuva, luz e paralaxe em shaders. Caixas, fones, móveis e o corpo dos aparelhos são sólidos calculados em `cabinets.gdshader`, `headphones.gdshader` e `furniture.gdshader`; toca-discos, válvulas e o que mais fica sobre um gabinete, em `model.gdshader`. O acabamento das laterais e do topo de cada aparelho está em `bodies.gd`. Toda a cena usa a mesma direção de profundidade (`view_lean`). Uma futura vista 3D substitui esta pasta.
- `src/ui/`: menu inicial, catálogo, propriedades, configurações e tutorial.
- `assets/`: gerados a partir da edição do navegador por `tools/native/`.

## Gerar o aplicativo

Requer Python com `ziglang`, o Godot 4.8 com os modelos de exportação e o `godot-cpp` em `native/.build/godot-cpp`.

```bash
native/extension/build.sh macos
godot --headless --path native --import
godot --headless --path native --export-release macOS "dist/Audio Lab.zip"
```

O aplicativo tem assinatura local, sem conta de desenvolvedor da Apple. Depois de extrair, assine de novo com `codesign --force --deep --sign - --entitlements <arquivo> "Audio Lab.app"` ou `rcodesign sign "Audio Lab.app"`: a assinatura criada pelo Godot no Linux fica incompleta.

## Testes

```bash
native/extension/build.sh linux
node tools/native/make-reference.cjs /tmp/reference   # grava o som e as regras do navegador
godot --headless --path native -s tests/systems.gd -- /tmp/reference
godot --headless --path native -s tests/laws.gd -- <pasta do export-equipment.cjs>
godot --headless --path native -s tests/gestures.gd
godot --headless --path native -s tests/collisions.gd
```

## Atualizar os aparelhos

```bash
node tools/native/export-equipment.cjs /tmp/equipment
python3 tools/native/pack-equipment.py /tmp/equipment native/assets/equipment
python3 tools/native/make-room-layers.py native/assets/rooms
python3 tools/native/make-night-views.py native/assets/rooms
cp /tmp/equipment/catalog.json native/assets/catalog.json
cp assets/audio/* native/assets/audio/
```

O exportador tira das imagens os botões, conectores e letreiros. `src/view/controls.gdshader` modela os botões em 3D, e `pack-equipment.py` define acabamento, fonte, tamanho e cor de cada letreiro.

Os tipos em `PENDING`, no exportador, ainda não foram portados. Projetos que os usam abrem sem eles e os conservam ao salvar.
