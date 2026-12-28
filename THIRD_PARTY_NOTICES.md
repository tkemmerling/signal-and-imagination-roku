# Licensing and third-party notices

## What ships in this repository

Copyright 2026 Todd Kemmerling. The original source, documentation and 22 tracked graphics are available under [Apache License 2.0](LICENSE). See [NOTICE](NOTICE). The project owner authorized this use of the four whale graphics, adapted from supplied artwork with AI assistance, and the 18 original interface graphics. The license covers rights the contributors can grant. It does not grant general trademark rights or rights to third-party media.

| Tracked images | Count | Scope |
| --- | ---: | --- |
| `icon-*.png`, `splash-*.jpg` | 4 | Channel tiles and launch screens |
| `backdrop-fade.png`, `detail-shade.png`, `rail-fade.png`, `reflection-fade.png`, `shade.png` | 5 | Gradients and shading |
| `concerts.png`, `continue.png`, `movies.png`, `search.png` | 4 | Collection graphics |
| `detail-check.png`, `detail-play.png`, `detail-star.png` | 3 | Detail controls |
| `thumb-down-*.png`, `thumb-up-*.png` | 6 | Rating states |

When redistributing covered files, follow [section 4 of Apache 2.0](https://www.apache.org/licenses/LICENSE-2.0), including carrying the license, retaining applicable notices, marking changed files and preserving relevant NOTICE attribution. The local installer includes the three licensing files in its package. Never redistribute a configured device ZIP because it contains a private credential.

## Separately installed software

The following versions describe a Windows test installation for build 0.15.0. Builds 0.16.0 through 0.18.0 and the 0.19.0 candidate retain the same Python constraints and npm lockfile. The candidate adds [wheel metadata and SHA-256 hashes](tools/wheel-manifest.json) for installation on Windows x64 with CPython 3.12. See [Python constraints](tools/requirements.txt) and the [npm lockfile](tools/package-lock.json). The project distributes references and integration code. It does not vendor the installed libraries, tools or runtimes.

| Component | Reviewed version | Declared license and use |
| --- | --- | --- |
| [Boto3](https://github.com/boto/boto3), [Botocore](https://github.com/boto/botocore) | 1.45.5 each | Apache-2.0. AWS operations. The inline Lambda handler uses the [runtime SDK](https://docs.aws.amazon.com/lambda/latest/dg/python-package.html), whose version can differ. |
| [Requests](https://github.com/psf/requests) | 2.34.2 | Apache-2.0. HTTP client for setup and artwork tools. |
| [urllib3](https://github.com/urllib3/urllib3) | 2.8.1 | MIT. Importer retry policy. |
| [@rokucommunity/brs](https://github.com/rokucommunity/brs) | 0.47.6 | MIT, Sean Barag. Offline BrightScript tests. |
| [BrighterScript](https://github.com/rokucommunity/brighterscript) | 0.73.10 | MIT, Bronley Plumb. Source validation. |
| [jpeg-js](https://github.com/eugeneware/jpeg-js) | 0.4.4 | BSD-3-Clause, Eugene Ware. Its encoder also carries Adobe's BSD notice and its decoder carries an Apache-2.0 notice from notmasteryet. Offline artwork conversion. |
| [FFmpeg](https://ffmpeg.org/legal.html) | Operator supplied | Optional DirectShow microphone measurement. The license depends on build options. The inspected executable identified itself as GPL-3.0-or-later. |

[requirements.txt](requirements.txt) declares Boto3 and Requests. Botocore and urllib3 arrive transitively and are imported directly. Other resolved Python packages were s3transfer and tzdata (Apache-2.0), charset-normalizer and jmespath (MIT), idna and python-dateutil (BSD-3-Clause), and certifi (MPL-2.0). Consult each installed distribution's license files for details.

The JavaScript tools install their own dependency trees. Examples include JSZip (MIT or GPL-3.0-or-later), pako (MIT and Zlib) and truncate-utf8-bytes (WTFPL). These tools run on the host. Review actual versions, component-level notices and source obligations before bundling any dependency or tool in a different distribution. This inventory does not replace upstream license texts.

The [CI workflow](.github/workflows/ci.yml) separately installs [Actionlint](https://github.com/rhysd/actionlint), [Gitleaks](https://github.com/gitleaks/gitleaks) and [pip-audit](https://github.com/pypa/pip-audit) on the runner. These tools are excluded from the Roku package.

## TMDB and other external material

The [TMDB API terms](https://www.themoviedb.org/api-terms-of-use), [attribution guidance](https://developer.themoviedb.org/docs/faq) and [logo guidelines](https://www.themoviedb.org/about/logos-attribution) apply separately. When TMDB mode is enabled, the application displays attribution in **Settings > Credits**. The operator supplies the approved logo locally. It is excluded from Git and from the Apache grant.

The standard API terms restrict commercial use, derivatives and cache duration. Read the [operating limits](docs/tmdb-setup.md#rights-and-retention) before enabling the integration. The repository contains no TMDB catalog, movie posters, backdrops, generated poster textures or videos. Supply only media you may lawfully use.

Roku, AWS and TMDB names identify compatible products and services. Their marks remain with their respective owners. No endorsement is implied.
