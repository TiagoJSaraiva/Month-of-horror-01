// Gera os builds de release para Windows, Linux e macOS e empacota um .zip de cada um.
// Uso: node scripts/build.mjs [windows] [linux] [macos]   (sem argumentos: os três)
// Saída: ../dist/entrega/TerrorMonthGame-<plataforma>.zip (dist/ é ignorado pelo git).
// Precisa dos export templates do Godot instalados (Editor > Manage Export Templates).
import { copyFileSync, existsSync, mkdirSync, readdirSync, rmSync } from "node:fs";
import { join, resolve } from "node:path";
import { isWindows, loadEnv, paint, projectRoot, run } from "./lib/common.mjs";
import { checkGodotVersion } from "./lib/godot-version.mjs";

const gameName = "TerrorMonthGame";
const distRoot = resolve(projectRoot, "..", "dist");
const stagingRoot = join(distRoot, "build");
const deliveryDir = join(distRoot, "entrega");

/**
 * Cada alvo: preset do export_presets.cfg, arquivo exportado (dentro da pasta de staging)
 * e como empacotar. `folder` é a pasta que vai dentro do zip; o macOS já sai do Godot como
 * zip com o .app, então só é copiado.
 */
const targets = {
    windows: { preset: "Windows Desktop", file: `${gameName}.exe`, folder: gameName },
    linux: { preset: "Linux", file: `${gameName}.x86_64`, folder: gameName },
    macos: { preset: "macOS", file: `${gameName}.zip`, folder: null },
};

/** Compacta o conteúdo de `source` (a pasta de staging) em `zipPath`, com `folder` na raiz do zip. */
function zipFolder(source, folder, zipPath) {
    // O tar do Windows 10+ (bsdtar) escreve .zip com -a; no Linux e no macOS usa-se o zip,
    // que preserva a permissão de execução do binário.
    // Caminho explícito: o tar do Git Bash (GNU) confunde "C:" com host remoto.
    const winTar = join(process.env.SystemRoot ?? "C:\Windows", "System32", "tar.exe");
    const result = isWindows
        ? run(winTar, ["-a", "-c", "-f", zipPath, "-C", source, folder])
        : run("zip", ["-r", "-q", zipPath, folder], { cwd: source });
    return result.status === 0 ? null : (result.output || String(result.error ?? "falha ao compactar"));
}

/** Exporta e empacota um alvo. Devolve a mensagem de erro, ou null se deu certo. */
function buildTarget(name) {
    const target = targets[name];
    const stage = join(stagingRoot, name);
    const content = target.folder ? join(stage, target.folder) : stage;
    rmSync(stage, { recursive: true, force: true });
    mkdirSync(content, { recursive: true });

    const exported = join(content, target.file);
    const result = run(process.env.GODOT_PATH, ["--headless", "--path", projectRoot, "--export-release", target.preset, exported]);
    // O Godot às vezes sai com 0 mesmo sem exportar; o arquivo é a prova.
    if (result.status !== 0 || !existsSync(exported)) {
        return `export falhou (código ${result.status}):\n${result.output.split("\n").filter((l) => /error|erro|fail/i.test(l)).join("\n") || result.output}`;
    }

    mkdirSync(deliveryDir, { recursive: true });
    const zipPath = join(deliveryDir, `${gameName}-${name}.zip`);
    rmSync(zipPath, { force: true });
    if (target.folder === null) {
        copyFileSync(exported, zipPath);
        return null;
    }
    // Windows: exe e pck lado a lado; o conteúdo da pasta inteira entra no zip.
    if (readdirSync(content).length === 0) {
        return "pasta de export vazia";
    }
    return zipFolder(stage, target.folder, zipPath);
}

loadEnv();
const version = checkGodotVersion();
if (!version.ok) {
    console.error(version.message);
    process.exit(1);
}

const requested = process.argv.slice(2).map((a) => a.toLowerCase());
const unknown = requested.filter((a) => !(a in targets));
if (unknown.length > 0) {
    console.error(`Alvo desconhecido: ${unknown.join(", ")}. Use: ${Object.keys(targets).join(", ")}.`);
    process.exit(1);
}
const names = requested.length > 0 ? requested : Object.keys(targets);

// Garante que o cache de importação existe, senão o export sai sem recursos.
run(process.env.GODOT_PATH, ["--headless", "--path", projectRoot, "--import"]);

let failed = 0;
for (const name of names) {
    console.log(`Exportando ${name}...`);
    const error = buildTarget(name);
    if (error) {
        failed += 1;
        console.log(paint("red", `FALHOU ${name}: ${error}`));
    } else {
        console.log(paint("green", `OK ${name}: ${join(deliveryDir, `${gameName}-${name}.zip`)}`));
    }
}
rmSync(stagingRoot, { recursive: true, force: true });
process.exit(failed === 0 ? 0 : 1);
