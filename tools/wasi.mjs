// Run a WASI program with the caller's directory, files and exit status.
// GAME_DATA names the directory that the playground serves as /data.
import fs from 'node:fs';
import {WASI} from 'node:wasi';

const [, , image, ...args] = process.argv;
const data = process.env.GAME_DATA ? {'/data': process.env.GAME_DATA} : {};
const wasi = new WASI({version: 'preview1', args: [image, ...args], env: process.env,
                       preopens: {'.': '.', '/': '/', ...data}, returnOnExit: true});
const {instance} = await WebAssembly.instantiate(fs.readFileSync(image), wasi.getImportObject());
process.exitCode = wasi.start(instance) & 255;
