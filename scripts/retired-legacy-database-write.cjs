module.exports = function retireLegacyDatabaseUtility() {
  console.error(
    'Disabled: this legacy database utility used privileged direct database access. ' +
      'Use authenticated application workflows for salon data and reviewed migrations for schema changes.',
  );
  process.exit(1);
};
