# CORS no back-end (Flutter Web / navegador)

No **Postman** a API responde `200`, mas no **navegador** aparece `ClientException: Failed to fetch`. Isso é quase sempre **CORS**: o browser só libera a resposta se o servidor do Render enviar cabeçalhos permitindo a origem do seu app (ex.: `http://localhost:51568`).

## O que fazer no Render (API)

Permita a origem do front (em dev pode usar `*` só para teste):

### FastAPI

```python
from fastapi.middleware.cors import CORSMiddleware

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # em produção: liste domínios exatos
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)
```

### Flask

```bash
pip install flask-cors
```

```python
from flask_cors import CORS
CORS(app, resources={r"/api/*": {"origins": "*"}})
```

### Express (Node)

```js
const cors = require("cors");
app.use(cors({ origin: true })); // ou origin: ["https://seu-dominio.com"]
```

## Pré-flight (OPTIONS)

`POST` com `Content-Type: application/json` dispara um pedido **OPTIONS** antes. O servidor precisa responder **200** a esse OPTIONS com os mesmos cabeçalhos CORS (frameworks acima costumam fazer isso automaticamente).

## Testar sem CORS

- Rode no **macOS** ou **Android/iOS**: não há CORS nativo como no web.
- Ou use Chrome só para dev: `flutter run -d chrome` com flags de desabilitar segurança web (não use em produção).

## URL da API via build

Se no futuro você expuser a API no **mesmo domínio** do front (proxy/reverse proxy), pode apontar o app assim:

```bash
flutter run -d chrome --dart-define=API_BASE_URL=https://seu-dominio.com/api
```

O padrão continua sendo `https://contabilizei-poc.onrender.com/api`.
