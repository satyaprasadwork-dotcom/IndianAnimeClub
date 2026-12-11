# Indian Anime Club

**Website:** https://indiananimeclub.com/  
**Founder:** Satya Prasad

## Our goal

Indian Anime Club is an independent, India-rooted community for people who care about anime beyond the latest trend. We want to create a welcoming space for anime fans in India to share perspectives, talk about storytelling and creative craft, celebrate fan creativity, and connect through a genuine respect for the medium.

The club is shaped by the experience of discovering anime before it was easy to find: downloading episodes over modem connections, watching DVDs, and sharing series with friends. Founder Satya Prasad has watched anime for more than 20 years. That history informs the club's belief that fandom is built through curiosity, shared memories, and people—not just social media hype or commercial promotion.

## Principles

- **India-focused:** centre the experiences, culture, and perspectives of anime fans in India.
- **Fan-first:** value community, thoughtful discussion, and creativity over hype.
- **Original and useful:** publish content with a clear purpose, context, and genuine added value.
- **Honest:** do not invent events, partnerships, team members, or claims of activity.
- **Respect creators:** respect copyright, attribution, and the work of anime studios, publishers, artists, and fans.
- **Welcoming:** support fans across experience levels and preferences without gatekeeping.
- **Privacy-aware:** explain analytics and data practices clearly and link to privacy information.

## Website structure

- `index.html` — home page and overview of the club.
- `about.html` — purpose, values, and India-focused scope.
- `leadership.html` — founder profile and leadership principles.
- `community-guidelines.html` — expectations for safe and respectful participation.
- `contact.html` — official ways to contact the club.
- `join.html` — how to join online or propose a future local group or event.
- `editorial-policy.html` — standards for original content, sourcing, corrections, and transparency.
- `privacy-policy.html` — analytics, contact information, third-party services, and privacy choices.
- `terms.html` — website terms of use.
- `disclaimer.html` — independence, intellectual property, opinions, and external links.
- `styles.css` — shared responsive design system for consistent navigation and footer.
- `robots.txt` and `sitemap.xml` — crawl guidance and the canonical sitemap.

## Technical notes

This is a static website deployed through the connected GitHub-to-Hostinger workflow. The `.htaccess` file supports Apache/LiteSpeed clean URLs for the root-level information pages and article files; the public canonical routes use trailing slashes (for example, `/about/` and `/some-article/`). Keep `sitemap.xml` and `robots.txt` in sync whenever indexable pages are added, removed, or renamed. The site uses Google Analytics with measurement ID `G-M4738D1ZND`; review the privacy notice if analytics configuration changes.

## Content and maintenance

- Do not add speculative event dates or present ideas as confirmed activities. There is no public event schedule at this time.
- Keep founder and leadership information factual; list additional leaders only after they formally join and agree to be represented.
- Prefer original explanations, informed commentary, and transparent sourcing over copied or lightly rewritten material.
- Review broken links, mobile navigation, metadata, accessibility, and sitemap entries whenever pages change.
- Privacy and legal pages are general website disclosures, not a substitute for jurisdiction-specific legal advice.

Indian Anime Club exists to build trust with India's anime community, one useful and honest interaction at a time.

## AdSense remediation and live verification (November 2026)

Source-code and browser regression checks now cover the preservation of article references, working archive categories, shareable pagination, and the original [watchlist planner](https://indiananimeclub.com/watchlist-planner/). The evidence register in [editorial/adsense-readiness-2026-11-03.md](editorial/adsense-readiness-2026-11-03.md) separates passing repository tests from Google account settings, custom-domain hosting, independent content verification, and real consent compliance. **A successful GitHub Pages deployment is not proof that every visitor is seeing the new custom-domain version or that AdSense approval is granted.**

## AI discovery and structured data

- `llms.txt` provides a curated Markdown guide to the site's published content for AI assistants; it is an emerging convention, not a guarantee of AI citation.
- `robots.txt` explicitly allows major search and AI crawlers (including training crawlers) to access public pages and maintains the `/scripts/` exclusion. Crawler compliance is voluntary, and hosting/CDN access controls must also permit bots.
- Static JSON-LD uses `Organization`/`WebSite`/`WebPage` for the homepage, `CollectionPage` plus `BreadcrumbList` for the article index, and `Article` plus breadcrumbs for published articles. Keep structured data consistent with visible content and canonical URLs.
- Test JSON-LD syntax and actual live HTTP responses after deployments. Allowing crawling does not guarantee indexing, search appearance, AI summaries or AdSense approval.
