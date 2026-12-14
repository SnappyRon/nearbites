module.exports = function (api) {
  api.cache(true);
  return {
    // babel-preset-expo (SDK 57) automatically appends `react-native-worklets/plugin`
    // when react-native-worklets is installed (required by Reanimated 4 and used by
    // @gorhom/bottom-sheet v5). Do NOT add the worklets/reanimated plugin here
    // manually, or worklets will be transformed twice.
    presets: ['babel-preset-expo'],
  };
};
