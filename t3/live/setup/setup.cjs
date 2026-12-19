// Run once with T3 Code's Electron runtime. Only the separate web client
// goes in the user's home folder. T3 handles selection and trust itself.
const { hash } = require("node:crypto");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");

function verifyTheme(staging) {
  const expected = fs.readFileSync(path.join(__dirname, "theme.sha256"), "utf8");
  const files = fs.readdirSync(path.join(staging, "blue-sea-dragon"), { recursive: true, withFileTypes: true });
  const checksums = [];

  for (const file of files) {
    if (file.isDirectory() || file.name === ".DS_Store") continue;
    if (!file.isFile()) throw new Error("Expected regular theme files. Extract the setup ZIP again.");

    const target = path.join(file.parentPath, file.name);
    const name = path.relative(staging, target).split(path.sep).join("/");
    checksums.push(`${hash("sha256", fs.readFileSync(target))}  ${name}\n`);
  }

  if (checksums.sort().join("") !== expected) {
    throw new Error("Incomplete or damaged theme. Extract the entire setup ZIP again.");
  }
}

function install() {
  const { exportClient, version } = require("./export.cjs");
  const parent = path.join(os.homedir(), "Blue Sea Dragon");
  const destination = path.join(parent, version);

  if (fs.existsSync(destination)) {
    throw new Error(`This folder already exists and was left untouched.\n${destination}\nTo reinstall, move it aside first.`);
  }

  fs.mkdirSync(parent, { recursive: true });

  const staging = fs.mkdtempSync(path.join(parent, ".setup-"));

  try {
    const guide = fs.readFileSync(path.join(__dirname, "INSTALL.txt"), "utf8");
    fs.writeFileSync(path.join(staging, "INSTALL.txt"), guide.replace("{version}", version));

    for (const name of ["LICENSE-Blue-Sea-Dragon.txt", "LICENSE-T3.txt", "blue-sea-dragon"]) {
      fs.cpSync(path.join(__dirname, name), path.join(staging, name), { recursive: true });
    }

    verifyTheme(staging);
    exportClient(staging);
    fs.renameSync(staging, destination);
  } catch (error) {
    fs.rmSync(staging, { recursive: true, force: true });
    throw error;
  }

  console.log(`
Blue Sea Dragon is ready for T3 Code ${version}.

1. Save your draft and choose View > Use Custom Frontend in T3 Code.
   Tap Alt to show the menu on Windows or Linux.
2. Paste this folder path into the field.

   ${destination}

3. Choose Trust and Use if you trust the frontend.

You can close this window and remove the extracted setup files.
Keep the folder shown above.`);
}

try {
  install();
} catch (error) {
  console.error("Blue Sea Dragon setup stopped. " + error.message);
  process.exitCode = 1;
}
