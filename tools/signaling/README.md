# Battlegrounds signaling server

Pairs two players by a 4-letter room code and passes their WebRTC connection setup between them.
The match itself runs directly between the players, not through this server.

Same server and protocol as Kaiju Clash and Darius Burst (the game currently defaults to the deployed
`wss://kaiju-clash-signal.onrender.com`). To give Battlegrounds its own, deploy this folder as a
Render Web Service (runtime Node, build `npm install`, start `node server.js`, Free) and change
`GameConfig.DEFAULT_SIGNALING_URL`.

No dependencies. Runs with Node 18 or newer:

    npm start        # listens on $PORT, or 9080
