# contabiliza_ai

A new Flutter project.

## API do chat (SmartConta)

- **POST** `https://contabilizei-poc.onrender.com/api/query`
- **Body (JSON):** `{ "question": "sua pergunta aqui" }`
- **Resposta (API):** `answer`, `question`, `sql` — o app só exibe o texto em `answer`.

Se no **navegador** aparecer `Failed to fetch` mas no Postman funciona, configure **CORS** no back-end. Guia: [docs/CORS_BACKEND.md](docs/CORS_BACKEND.md).

### Testar no Web sem mudar o back-end (proxy local)

Em **dois terminais**:

```bash
dart run tool/cors_proxy.dart
```

```bash
flutter run -d web-server --dart-define=API_BASE_URL=http://127.0.0.1:8787/api
```

O proxy escuta em `127.0.0.1:8787`, repassa `POST /api/query` para o Render e devolve a resposta com `Access-Control-Allow-Origin: *`. **Só para desenvolvimento.**

Opcional (outra URL de API): `dart run tool/cors_proxy.dart --upstream=https://outro-host.com`

Opcional: `flutter run --dart-define=API_BASE_URL=https://seu-proxy/api`

## Histórico no Firestore (protótipo)

- **Cadastro:** cria `users/{uid}` com `email`, `createdAt`, `updatedAt`.
- **Chats:** `users/{uid}/chats/{chatId}` (`title`, `createdAt`, `updatedAt`).
- **Mensagens:** `users/{uid}/chats/{chatId}/messages/{msgId}` (`sender`, `text`, `createdAt`).
- **Regras abertas (só demo):** copie [docs/firestore.rules.prototipo](docs/firestore.rules.prototipo) nas regras do console.

Usuários antigos (antes desta versão) ganham o documento em `users/{uid}` ao abrir o app (`syncUserProfile`).

**Deploy (ex.: Vercel):** o `main.dart` ativa **long-polling** no Firestore só na web, para evitar `Unable to establish connection on channel` atrás de CDN/proxy. Em **Authentication → Domínios autorizados**, inclua `seu-app.vercel.app`.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
