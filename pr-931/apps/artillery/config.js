// written by scripts/web-build.sh
var qbrtConfig = {
  "name": "artillery",
  "program": "/app/artillery",
  "args": [],
  "title": "Hoverlob",
  "data": false,
  "persist": [
    "/app",
    "/home/web_user"
  ],
  "startDir": "/home/web_user",
  "touch": {
    "dpad": true,
    "buttons": [
      {
        "label": "PgUp",
        "code": "PageUp"
      },
      {
        "label": "PgDn",
        "code": "PageDown"
      },
      {
        "label": "Fire",
        "code": "Space"
      },
      {
        "label": "Esc",
        "code": "Escape"
      }
    ]
  }
};
