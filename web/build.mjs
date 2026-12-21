// web/src → web/dist 로 묶기(학생 게임용 primerace-net.js, 교사 콘솔 teacher.js) + 정적 파일 복사
import { build } from "esbuild";
import { cpSync, mkdirSync } from "node:fs";

mkdirSync("dist", { recursive: true });
const common = { bundle: true, minify: true, format: "iife", target: ["chrome90", "safari14"], platform: "browser", legalComments: "none" };
await build({ ...common, entryPoints: ["src/bridge.js"], outfile: "dist/primerace-net.js" });
await build({ ...common, entryPoints: ["src/teacher.js"], outfile: "dist/teacher.js" });
cpSync("public", "dist", { recursive: true });
console.log("web/dist 완료");
