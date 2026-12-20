# Security and privacy

## Reporting a concern

Keep sensitive reports out of public issues, discussions and pull requests. If GitHub offers **Report a vulnerability** under this repository's Security tab, use that private form. Otherwise ask the maintainer for a private contact method without describing the issue publicly.

Include the affected build, affected component and impact using synthetic examples. Omit passwords, PINs, tokens, signed URLs, deployment identifiers, personal library names, raw logs, device captures and packages.

## Protect an installation

- Use a dedicated private bucket. Lambda can read objects across that bucket. Separate media access from the operator permissions used to deploy the stack and publish artwork.
- Keep the installer password, the six-digit PIN and device credential separate. Changing the PIN only changes access to the local interface.
- Keep `.local/` private. The sideloader embeds the device credential in the in-memory ZIP. Never publish it as a release asset. Use a trusted LAN for installation.
- Protect [S3 presigned URLs](https://docs.aws.amazon.com/AmazonS3/latest/userguide/using-presigned-url.html) like credentials. Anyone holding a valid link can use its granted access until it expires or that access is revoked.

## If a package or credential is exposed

Stop distribution and contact the deployment operator privately. Treat the embedded device token as compromised. Coordinate replacement of the service credential and reinstallation of every affected client. Previously issued S3 links can remain usable after an API credential change. Review access and contain any remaining exposure separately. For an exposed TMDB token, replace the token through the provider and update the protected local copy.

The deployment wrapper initializes new installations and reuses existing credentials for updates. It has no automatic rotation or lost-token recovery command. Preserve the deployment record while investigating.
