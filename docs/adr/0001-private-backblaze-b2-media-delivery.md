# Self-host media in a private Backblaze B2 bucket with presigned URLs

All **Episodes** and **Movies** are stored as clean video objects inside a private Backblaze B2 bucket, and the mobile app streams or saves **Offline Downloads** directly from B2 using short-lived S3-compatible presigned URLs issued by our catalog API. We rejected third-party video embeds because they inject ads or malicious popups, break **Complete Series** continuity when upstream clips are removed, and prevent legal or reliable in-app **Offline Downloads**; keeping the bucket private prevents hotlinking and scraping from exhausting B2's free egress allowance.

## Considered Options

- **Third-party embed providers or YouTube/TikTok embeds**: Rejected due to ad/malware injection on free embed hosts, no guarantee that all episodes remain online, and platform restrictions against offline downloading.
- **Public Backblaze B2 bucket with a static JSON manifest**: Rejected because permanent public URLs allow anyone to scrape or hotlink the catalog and burn through free monthly egress.
- **Proxying Backblaze B2 video bytes through free Cloudflare CDN**: Rejected because Cloudflare Self-Serve Terms (Section 2.8) prohibit serving disproportionate video traffic through free/pro proxied domains unless paying for Cloudflare Stream. Direct-to-B2 presigned URLs remain 100% compliant and free within B2's 10 GB storage / 3x egress tier.
