// Use the installed Electron runtime's read-only ASAR API. Only web assets
// belong in a custom frontend. The desktop bridge and server stay in T3.
const fs = require("node:fs");
const path = require("node:path");

const supported = ["0.1.16", "0.1.17"];
const app = path.join(process.resourcesPath, "app.asar");
const { name, version } = JSON.parse(fs.readFileSync(path.join(app, "package.json"), "utf8"));

if (name !== "t3code" || !supported.includes(version)) {
  throw new Error(`This download supports T3 Code ${supported.join(" and ")}. Found ${name} ${version}.`);
}

const client = path.join(app, "apps/server/dist/client");
const include = `    <link rel="stylesheet" href="/blue-sea-dragon/live.css">
    <script type="module" src="/blue-sea-dragon/main.mjs"></script>
`;

function copyDirectory(destination, folder) {
  for (const entry of fs.readdirSync(path.join(client, folder), { withFileTypes: true })) {
    const relative = path.join(folder, entry.name);
    const target = path.join(destination, relative);

    if (entry.isDirectory()) {
      fs.mkdirSync(target, { recursive: true });
      copyDirectory(destination, relative);
    } else if (entry.isFile() && relative !== "index.html") {
      fs.writeFileSync(target, fs.readFileSync(path.join(client, relative)));
    }
  }
}

function exportClient(destination) {
  const html = fs.readFileSync(path.join(client, "index.html"), "utf8");

  if (html.split("</head>").length !== 2 || !fs.existsSync(path.join(client, "third-party-licenses.json"))) {
    throw new Error("Expected T3 Code's bundled web frontend.");
  }

  copyDirectory(destination, "");
  fs.writeFileSync(path.join(destination, "index.html"), html.replace("</head>", include + "  </head>"));
}

if (require.main === module) {
  exportClient(process.argv[2]);
  console.log(version);
}

module.exports = { exportClient, version };
