// Löscht das Chrome-Profil eines Testlaufs. Eigener Prozess: Er räumt auch auf, wenn der Lauf abgebrochen wird, und wartet, bis Chrome die Dateien loslässt
import { spawn } from 'node:child_process'; import { rmSync } from 'node:fs'; import { fileURLToPath } from 'node:url';
const ich = fileURLToPath(import.meta.url), warte = ms => new Promise(r => setTimeout(r, ms)), lebt = pid => { try { process.kill(pid, 0); return true; } catch { return false; } };
const los = (...a) => spawn(process.execPath, [ich, ...a], { detached: true, stdio: 'ignore', windowsHide: true }).unref();
export const putzer = (prof, chrome) => los(process.pid, chrome.pid, prof, 'weiter');
if (process.argv[1] === ich) {
  const [lauf, chrome, prof, weiter] = process.argv.slice(2);
  if (weiter) { los(lauf, chrome, prof); process.exit(); } // zweiter Start ohne lebenden Elternprozess: Git Bash beendet beim Abbruch sonst den ganzen Prozessbaum samt Helfer
  while (lebt(+lauf)) await warte(1000);
  for (let k = 0; k < 300; k++) { if (k === 15 && lebt(+chrome)) process.kill(+chrome); try { rmSync(prof, { recursive: true, force: true }); break; } catch { await warte(1000); } }
}
