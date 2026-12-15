# Packaging the fastText model

The Flutter asset `assets/ml/silverguard_fasttext_fusion.onnx` contains the trained graph and weights in one file. A normal checkout is ready to build and runs offline.

To refresh it, use the training project's Python environment with `onnx` installed. Keep the exported graph and its matching `.onnx.data` weights together in the training project's `model` directory. From the app repository, supply that graph path as `source`:

```python
from pathlib import Path
import onnx

source = Path(input("Path to the training export (.onnx): "))
model = onnx.load(source, load_external_data=True)
target = Path("assets/ml/silverguard_fasttext_fusion.onnx")
onnx.save_model(model, target, save_as_external_data=False)
onnx.checker.check_model(str(target))
```

Check the export’s feature order, hash buckets and class order against `lib/services/fasttext_features.dart` and `lib/models/sms_message.dart` before rebuilding. If replacing the model in a later release, version the asset filename to invalidate the ONNX plugin’s extracted-file cache.
