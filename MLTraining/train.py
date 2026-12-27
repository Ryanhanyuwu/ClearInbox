"""Small synthetic baseline. No message corpus or user input."""
from itertools import product
from pathlib import Path
from sklearn.linear_model import Ridge
from coremltools.proto import Model_pb2

names = ["link", "urgent", "credentials", "prize", "promotion"]
rows = list(product([0, 1], repeat=len(names)))
labels = [int((link and (urgent or credentials or prize)) or
              (urgent and credentials) or (prize and promo))
          for link, urgent, credentials, prize, promo in rows]
model = Ridge(alpha=0.25).fit(rows, labels)
spec = Model_pb2.Model(specificationVersion=1)
for name in names:
    spec.description.input.add(name=name).type.doubleType.SetInParent()
spec.description.output.add(name="risk").type.doubleType.SetInParent()
spec.description.predictedFeatureName = "risk"
spec.glmRegressor.weights.add().value.extend(model.coef_)
spec.glmRegressor.offset.append(model.intercept_)
data = spec.SerializeToString()
loaded = Model_pb2.Model.FromString(data)
for row, expected in zip(rows, model.predict(rows)):
    reg = loaded.glmRegressor
    score = reg.offset[0] + sum(x*w for x, w in zip(row, reg.weights[0].value))
    assert abs(score - expected) < 1e-8
    print(row, round(score, 2))
(Path(__file__).resolve().parents[1] / "Core/Risk.mlmodel").write_bytes(data)
