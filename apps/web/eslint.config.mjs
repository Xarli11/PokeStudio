// @ts-check
import nextCoreWebVitals from 'eslint-config-next/core-web-vitals';

import { baseConfig } from '../../packages/config/eslint-base.mjs';

export default [
  ...baseConfig,
  ...nextCoreWebVitals,
  {
    ignores: [
      '.next/**',
      '.open-next/**',
      '.wrangler/**',
      '*.config.mjs',
      '*.config.ts',
      'next-env.d.ts',
    ],
  },
];
