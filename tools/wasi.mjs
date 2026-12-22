// Run a WASI program with the caller's directory, files and exit status.
import fs from 'node:fs';
import {WASI} from 'node:wasi';

const [, , image, ...args] = process.argv;
const wasi = new WASI({version: 'preview1', args: [image, ...args], env: process.env,
                       preopens: {'.': '.', '/': '/'}, returnOnExit: true});
const {instance} = await WebAssembly.instantiate(fs.readFileSync(image), wasi.getImportObject());
process.exitCode = wasi.start(instance) & 255;
