console.error('This legacy test/demo helper is disabled because it used embedded account data and lacked a verified non-production target. Use the guarded npm run qa:run command for read-only kiosk/queue smoke checks.');
process.exitCode = 1;
