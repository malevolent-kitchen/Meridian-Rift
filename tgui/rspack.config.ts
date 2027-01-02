import path from 'node:path';

import { defineConfig } from '@rspack/cli';
import rspack, { type StatsOptions } from '@rspack/core';

export function createStats(verbose: boolean): StatsOptions {
  return {
    assets: verbose,
    builtAt: false,
    cached: false,
    children: false,
    chunks: false,
    colors: true,
    entrypoints: true,
    hash: false,
    modules: false,
    performance: false,
    timings: verbose,
    version: verbose,
  };
}

const dirname = path.resolve();
const browsers = 'edge >= 109'; // @mod ADDITION - The last one for Windows 7 and 8. The JS and CSS steps don't look at the target at the bottom

export default defineConfig({
  context: dirname,
  devtool: false,
  entry: {
    tgui: './packages/tgui',
    'tgui-panel': './packages/tgui-panel',
    'tgui-say': './packages/tgui-say',
    'tgui-chat-dark': './packages/tgui-chat-dark',
    'tgui-escape-menu': './packages/tgui-escape-menu',
    'tgui-lobby': './packages/tgui-lobby',
  },
  mode: 'production',
  module: {
    rules: [
      {
        test: /\.([tj]s(x)?|cjs)$/,
        type: 'javascript/auto',
        use: [
          {
            loader: 'builtin:swc-loader',
            options: {
              env: { targets: browsers }, // @mod ADDITION - By default it's ES5, where every spread, class and async is a slow helper
              jsc: {
                parser: {
                  syntax: 'typescript',
                  tsx: true,
                },
                transform: {
                  react: {
                    runtime: 'automatic',
                  },
                },
              },
            },
          },
        ],
      },
      {
        test: /\.(s)?css$/,
        type: 'javascript/auto',
        use: [
          rspack.CssExtractRspackPlugin.loader,
          'css-loader',
          {
            loader: 'sass-loader',
            options: {
              api: 'modern-compiler',
              implementation: 'sass-embedded',
            },
          },
        ],
      },
      {
        test: /\.(png|jpg)$/,
        // @mod ADDITION START - CSS textures ship inside the cached bundle.
        exclude: [
          /(?:aphelion-grain-blue-noise-512\.png|glowstick-liquid\.png|scavenger-rust\.jpg|hephaestus-gunmetal\.jpg)$/,
          // The markings rooms' pixel props (their textures are the markings_room module's).
          /[\\/]assets[\\/]markings[\\/][^\\/]+\.(?:png|jpg)$/,
        ],
        // @mod ADDITION END
        type: 'asset/resource',
        generator: {
          filename: '[name][ext]',
        },
      },
      // @mod ADDITION START - MERIDIAN_UI
      {
        // Fonts and the theme material tiles stay self-contained in
        // BYOND's asset-cached stylesheet, with no extra resource requests.
        test: [
          /(?:\.(?:woff2|otf|ttf)|aphelion-grain-blue-noise-512\.png|glowstick-liquid\.png|scavenger-rust\.jpg|hephaestus-gunmetal\.jpg)$/,
          /[\\/]assets[\\/]markings[\\/][^\\/]+\.(?:png|jpg)$/,
        ],
        type: 'asset/inline',
      },
      // @mod ADDITION END

      {
        test: /\.svg$/,
        oneOf: [
          {
            issuer: /\.(s)?css$/,
            type: 'asset/inline',
          },
          {
            type: 'asset/resource',
          },
        ],
        generator: {
          filename: '[name][ext]',
        },
      },
    ],
  },
  optimization: {
    emitOnErrors: false,
    // @mod ADDITION START - By default the CSS is for browsers without :is(), which get every such rule two more times
    minimizer: [
      new rspack.SwcJsMinimizerRspackPlugin(),
      new rspack.LightningCssMinimizerRspackPlugin({
        minimizerOptions: { targets: [browsers] },
      }),
    ],
    // @mod ADDITION END
  },
  output: {
    path: path.resolve(dirname, 'public'),
    filename: '[name].bundle.js',
    chunkFilename: '[name].bundle.js',
    chunkLoadTimeout: 15000,
    publicPath: '/',
    assetModuleFilename: '[name][ext]',
  },
  performance: {
    hints: false,
  },
  plugins: [
    new rspack.CssExtractRspackPlugin({
      chunkFilename: '[name].bundle.css',
      filename: '[name].bundle.css',
    }),
    new rspack.EnvironmentPlugin({
      NODE_ENV: 'production',
    }),
    new rspack.CircularDependencyRspackPlugin({
      failOnError: true,
      exclude: /node_modules/,
    }),
    new rspack.IgnorePlugin({
      resourceRegExp: /\.test\.tsx?$/,
      contextRegExp: /__mocks__/,
    }),
  ],
  resolve: {
    extensions: ['.tsx', '.ts', '.js', '.jsx'],
    alias: {
      tgui: path.resolve(dirname, './packages/tgui'),
      'tgui-panel': path.resolve(dirname, './packages/tgui-panel'),
      'tgui-say': path.resolve(dirname, './packages/tgui-say'),
      'tgui-escape-menu': path.resolve(dirname, './packages/tgui-escape-menu'),
      'tgui-lobby': path.resolve(dirname, './packages/tgui-lobby'),
      'tgui-dev-server': path.resolve(dirname, './packages/tgui-dev-server'),
    },
  },
  stats: createStats(true),
  target: ['web', 'browserslist:edge >= 123'],
});
