<p align="center">
  <img src="assets/images/logo_tarogram.png" alt="TaroGram" width="180" />
</p>

<h1 align="center">TaroGram</h1>

<p align="center">
  <b>Cliente de mensajería estilo Telegram, hecho en Flutter.</b><br />
  Proyecto final de Programación de Aplicaciones Móviles — Instituto Tecnológico de Mérida.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-3.44%2B-02569B?logo=flutter&logoColor=white" alt="Flutter" />
  <img src="https://img.shields.io/badge/Firebase-Auth%20%2B%20Firestore-FFCA28?logo=firebase&logoColor=black" alt="Firebase" />
  <img src="https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white" alt="Android" />
</p>

---

## Qué es

TaroGram es un clon de Telegram para Android. Se entra con número de teléfono, como en Telegram: Firebase manda un código de verificación por SMS y la primera vez crea la cuenta y guarda el perfil en Firestore (`usuarios/{uid}`).

Los chats usan datos de ejemplo en local con respuestas simuladas. El chat en tiempo real con Firestore es la fase 2 del proyecto.

## Funciones

- **Login por teléfono** — número a 10 dígitos (+52), código de verificación de 6 dígitos, reenvío de código y bloqueo anti-spam del botón mientras verifica.
- **Lista de chats** — buscador, avatares con iniciales, último mensaje, hora y contador de no leídos.
- **Sala de chat** — burbujas propias y del contacto con hora y palomitas de leído, adjuntos y emojis.
- **Adjuntos** — cámara, galería (solo imágenes) y archivos (solo documentos). Las imágenes se ven en el chat y los archivos como tarjeta.
- **Emojis** — selector de emojis de código abierto que inserta en el campo de texto.
- **Estados** — estados de ejemplo y propios (texto o foto), con visor a pantalla completa.
- **Nuevo chat y nuevo grupo** — buscar contacto y abrir o crear el chat; crear grupo con nombre y varios contactos.
- **Mensajes guardados** — chat fijado arriba; se guarda un mensaje con pulsación larga.
- **Ajustes** — foto de perfil, foto de portada y 3 temas: **TaroGram** (morado), **Telegram** (azul) y **WhatsApp** (verde), con persistencia.
- **Menú de opciones** — el mismo menú en la lista de chats y dentro del chat (nuevo grupo, nuevo chat, mensajes guardados, estados, ajustes y volver a la lista).

## Tecnologías

| Capa | Herramienta |
| ---- | ----------- |
| UI | Flutter (Material 3) |
| Auth | Firebase Authentication (teléfono / SMS) |
| Datos | Cloud Firestore (perfil `usuarios/{uid}`) |
| Local | `shared_preferences`, `path_provider` |
| Multimedia | `image_picker`, `file_picker`, `emoji_picker_flutter` |
| Estado | `StatefulWidget` + `setState()` |

## Cómo correrlo

```bash
flutter pub get
flutter run
```

Para compilar el APK:

```bash
flutter build apk --release
```

### Probar el login

El login usa Firebase Phone Auth. Para la demo, el proyecto tiene un **número de prueba** (no recibe SMS real, se escribe el código directo):

- Número: `+52 9994255490`
- Código: `123456`

> `android/app/google-services.json` y `lib/firebase_options.dart` no se suben al repo (están en `.gitignore`). Cada quien los genera desde su propio proyecto de Firebase o los pide al equipo.

## Estructura del proyecto

```text
lib/
├── main.dart                    # Entrada, tema y pantalla inicial
├── firebase_options.dart        # Configuración de Firebase (no se sube)
├── theme/
│   └── app_theme.dart           # Temas TaroGram / Telegram / WhatsApp
├── models/
│   ├── usuario.dart             # Usuario y contacto
│   ├── chat.dart                # Conversación: contacto + mensajes
│   ├── mensaje.dart             # Mensaje (texto, imagen o archivo)
│   └── estado.dart              # Estado (texto o foto)
├── data/
│   ├── datos_ejemplo.dart       # Chats, contactos y respuestas de ejemplo
│   ├── estados_local.dart       # Estados guardados en local
│   ├── perfil_local.dart        # Perfil y tema guardados en local
│   └── perfil_usuario.dart      # Perfil en Firestore (usuarios/{uid})
├── utils/
│   └── validadores.dart         # Validación de teléfono y nombre
├── widgets/
│   ├── menu_opciones.dart       # Menú de 3 puntos (reutilizable)
│   ├── tarjeta_chat.dart        # Renglón de la lista de chats
│   ├── burbuja_mensaje.dart     # Burbuja de mensaje
│   └── logo_tecgram.dart        # Logo y avatar con iniciales
└── screens/
    ├── pantalla_login.dart          # Login por teléfono
    ├── pantalla_verificacion.dart   # Código de 6 dígitos
    ├── pantalla_chats.dart          # Lista de chats
    ├── pantalla_chat.dart           # Sala de chat
    ├── pantalla_ajustes.dart        # Ajustes, foto, portada y temas
    ├── pantalla_estados.dart        # Estados y visor
    ├── pantalla_nuevo_chat.dart     # Crear / abrir chat
    └── pantalla_nuevo_grupo.dart    # Crear grupo
```

## Estado y pendientes

- [x] Login por teléfono con Firebase (número de prueba)
- [x] Lista de chats, sala de chat y respuestas simuladas
- [x] Ajustes, temas, estados, grupos y mensajes guardados
- [x] Adjuntos (cámara, galería, archivos) y emojis
- [ ] Chat en tiempo real con Firestore (fase 2)
- [ ] Ícono launcher con el logo de TaroGram

## Equipo

- **Oswaldo Carrillo Moreno** — app, UI y rebrand a TaroGram
- **Diego Canché Pacheco** — Firebase (Auth + Firestore) y chat en tiempo real (fase 2)

## Convenciones de commits

Se usa [Conventional Commits](https://www.conventionalcommits.org/) en inglés:

| Prefijo | Para qué |
| ------- | -------- |
| `feat:` | Nuevas pantallas o funciones |
| `fix:` | Corrección de bugs |
| `ui:` | Estilos, colores, bordes o márgenes |
| `refactor:` | Limpieza de código o extracción de widgets |
| `docs:` | Cambios en documentación |
| `chore:` | Dependencias y configuración |
