// written by scripts/web-build.sh
var qbrtConfig = {
  "name": "deepcable",
  "program": "/app/deepcable",
  "args": [],
  "title": "Deepcable",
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
        "label": "Pause",
        "code": "KeyP"
      },
      {
        "label": "Sound",
        "code": "KeyM"
      },
      {
        "label": "Enter",
        "code": "Enter"
      },
      {
        "label": "Esc",
        "code": "Escape"
      }
    ]
  }
};
