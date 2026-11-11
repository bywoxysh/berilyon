/// Compatibility names are isolated here so existing device data can move to
/// Berilyon. New writes and product identifiers always use the current name.
const legacyWindowsSupportFolder = 'qubecord_flutter';

String? legacyStorageKey(String current) => current.startsWith('berilyon.')
    ? 'qubecord.${current.substring('berilyon.'.length)}'
    : null;
