swagger: "2.0"
info:
  title: ${title}
  version: "1.0.0"
schemes:
  - https
produces:
  - application/json
paths:
  /discord/interactions:
    post:
      operationId: discordInteractions
      x-google-backend:
        address: ${proxy_url}/discord/interactions
        path_translation: CONSTANT_ADDRESS
      responses:
        "200":
          description: OK
  /draw:
    post:
      operationId: webDraw
      x-google-backend:
        address: ${proxy_url}/draw
        path_translation: CONSTANT_ADDRESS
      responses:
        "202":
          description: Accepted