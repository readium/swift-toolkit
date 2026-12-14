module.exports = {
  transform: {
    "^.+\\.[jt]s$": ["ts-jest", { tsconfig: "tsconfig.test.json" }],
  },
  testMatch: ["**/*.test.ts"],
  testEnvironment: "jsdom",
};
