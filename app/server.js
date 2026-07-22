const http = require('http');
const os = require('os');

const INSTANCE_ID = process.env.INSTANCE_ID || "unknown";
const AZ = process.env.AZ || "unknown";

const server = http.createServer((req, res) => {

  if (req.url === "/health") {
    res.writeHead(200, { "Content-Type": "application/json" });
    res.end(JSON.stringify({
      status: "healthy",
      instance: INSTANCE_ID,
      az: AZ
    }));
    return;
  }

  res.writeHead(200, { "Content-Type": "text/html" });

  res.end(`
<html>
<body>
<h1>Load Balanced Application</h1>
<p>Instance: ${INSTANCE_ID}</p>
<p>Availability Zone: ${AZ}</p>
<p>Hostname: ${os.hostname()}</p>
</body>
</html>
`);

});

server.listen(80, "0.0.0.0");