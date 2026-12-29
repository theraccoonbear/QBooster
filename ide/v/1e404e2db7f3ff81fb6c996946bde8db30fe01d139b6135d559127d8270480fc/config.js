// written by scripts/web-build.sh
var qbrtConfig = {
  "name": "qb64pe",
  "program": "/app/qb64pe",
  "args": [],
  "title": "QB64-PE IDE",
  "data": true,
  "persist": [
    "/home/web_user"
  ],
  "startDir": "/home/web_user",
  "credits": true,
  "touch": {
    "keyboard": {
      "actions": [
        {
          "label": "Run",
          "keys": [
            "F5"
          ]
        },
        {
          "label": "Save",
          "keys": [
            "ControlLeft",
            "KeyS"
          ]
        },
        {
          "label": "Undo",
          "keys": [
            "ControlLeft",
            "KeyZ"
          ]
        }
      ]
    }
  },
  "shell": "web-ide/shell.mjs",
  "fixedArgs": true,
  "jspiOnly": true
};
