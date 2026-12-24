<div align="center">

![Open Helpdesk](banner.png)

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blue.svg)](https://www.gnu.org/licenses/agpl-3.0)

[Get Started](#get-started) · [Features](#features) · [Self-Hosting](#self-hosting) · [Contributing](#contributing)

</div>

---

## What is Open Helpdesk?

Open Helpdesk is a full-featured, multi-tenant helpdesk system for people who support more than one client: each client gets its own space (portal, mailboxes, branding), and your agents work from one queue across all of them.

**Why Open Helpdesk?**
- **Simple** — clean, modern interface anyone understands in minutes
- **Open** — self-host with full control, or use our managed cloud
- **Complete** — all the features your agents need, ready out of the box
- **Fairly priced** — in the cloud you pay per agent in each workspace, with Professional as an optional extra for the workspaces that need it; on your own servers it is free and complete

## Features

- **Ticket Management** — Full lifecycle: create, assign, pick up, transfer, resolve, discard. Priority, categories, custom fields
- **Teams** — Named groups of agents (Level 2, Out of hours…) that can belong to departments. A ticket can be assigned to several agents and teams at once, with collaborators who read and write its internal notes, team mentions, and statistics per team
- **Kanban Board** — Drag-and-drop board view with custom ordering per column
- **Transfer Requests** — Agents request ticket transfers, recipients accept or reject
- **Knowledge Base** — Help articles organized by category, public portal with search (or private, for agents only), WYSIWYG editor
- **AI Writing Assistant** — Improve and translate replies with Claude, OpenAI, Gemini, Groq, Mistral, OpenRouter, Ollama or any OpenAI-compatible API, set in Administration
- **Reports & CSAT** — Key figures with how they moved against the previous period, tickets per day, breakdowns by status and satisfaction, lists by category, priority, organization, agent and team, statistics pages per agent and per team, and customer satisfaction surveys
- **SLA Tracking** — Response and resolution time targets per priority with automatic breach detection
- **Canned Responses** — Predefined replies with "/" quick inserter for faster agent responses
- **Custom Fields** — 6 field types (text, number, select, multi-select, date, checkbox) per workspace
- **Audit Log** — Track every action across your workspace with detailed metadata
- **System Logs** — Admin-level logs for platform-wide visibility into system events
- **Date & Timezone Preferences** — Per-user date format and timezone settings
- **Public API & Webhooks** — REST API with scoped API keys and signed webhook events. Documentation at `/docs` on every instance ([cloud docs](https://openhelpdesk.dev/docs))
- **Customer Portal** — Public ticket form, magic link tracking, embeddable widget; can be closed so that customers sign in instead
- **Roles & Permissions** — 30+ granular permissions across 4 roles (Admin, Supervisor, Agent, Reporter)
- **Ticket Followers** — Follow tickets for updates, @mentions auto-add followers with read-only access
- **Workspaces** — Multi-tenant isolation with custom color palettes and branding
- **System Email Settings** — Configure SMTP from the Admin UI, no environment variables needed
- **Email addresses** — Each address receives by IMAP and replies from itself (its own SMTP account or the workspace server); a default sender covers tickets opened in the portal or the dashboard
- **Invitations** — Invite agents by email, copy invite link, invitation-only signup for selfhosted
- **Comments & Mentions** — Mention agents and teams with autocomplete, timestamps on every comment
- **Email-to-Ticket (IMAP)** — Customers send an email, a ticket is created. Replies become comments. Universal IMAP polling works with any mail server. Import backlog, poll now, pause/resume controls. Configured entirely from the UI
- **Mailbox Address Filtering** — Take emails sent to the address itself or to its aliases
- **Email Notifications** — Smart notifications only to ticket stakeholders, configurable per-event
- **In-App Notifications** — Real-time polling, click to open ticket, mark as read, per-event preferences
- **Data Migration** — Export and import workspace data between instances with duplicate detection
- **File Attachments** — Filesystem or S3-compatible storage, drag & drop, clipboard paste, image lightbox
- **Tags** — Color-coded tags per workspace for flexible organization
- **SSO / Token Exchange** — Embed Open Helpdesk in your product with single API call authentication
- **Google Sign-In** — One-click OAuth login with multi-frontend redirect support
- **Dark Mode** — 5 theme options: System, Light, Light Border, Dark, Dark Deep
- **i18n** — Full English, British English and Spanish translations, including email templates

## Screenshots

![The ticket queue of an IT provider, with tickets from several clients, their status and the agents and teams that have them](screenshots/queue.png)

![A ticket with the customer's replies and the agents' internal notes](screenshots/ticket.png)

![Reports: key figures with how they moved against the previous period, and tickets created and resolved per day](screenshots/reports-page.png)

*The data shown is a fictional provider, "Harbour IT".*

## Tech Stack

| Layer | Technology |
|-------|-----------|
| Backend | NestJS, TypeORM, PostgreSQL 19 |
| Frontend | React 19, Vite, Tailwind CSS 4 |
| Storage | Filesystem (default) or S3-compatible (AWS, MinIO, Hetzner) |
| Email | Resend / SMTP / Postmark |
| Auth | JWT with refresh tokens |
| Deploy | Docker, Coolify |

## Repositories

| Repository | Description |
|-----------|-------------|
| [open-helpdesk-backend](https://github.com/Hyzokaaa/open-helpdesk-backend) | NestJS API — clean architecture, domain services, unit tests |
| [open-helpdesk-client](https://github.com/Hyzokaaa/open-helpdesk-client) | React SPA — custom UI components, i18n, dark mode |

## Get Started

### Option 1: Managed Cloud

Sign up at [openhelpdesk.dev](https://openhelpdesk.dev) and try it free for 7 days with the Professional features open, no card required. The trial includes one workspace; more need a paid plan.

After that you pay for each agent in each workspace (admins, supervisors and agents, the owner included; customers and contacts never count), plus VAT or sales tax where it applies:

| | Monthly | Yearly (two months free) |
|---|---|---|
| Per agent, per workspace | £10 / $13 / €12 | £100 / $130 / €120 |
| Professional, per workspace (optional) | + £15 / $20 / €18 | + £150 / $200 / €180 |

Someone who works in three workspaces counts in each of the three, and every workspace has at least one agent. Professional is chosen workspace by workspace and does not depend on the number of agents. Example: 3 agents working in 2 workspaces, one of them Professional, is 6 × £10 + £15 = £75 a month. There is one invoice per account, and up to 50 agents per workspace (for more, talk to us).

Standard includes tickets, teams, departments, organizations, projects, email to ticket and email rules, the portal, the knowledge base, canned responses, reports, notices, the audit log, export and import, and your name and logo. Professional adds a custom domain, your own colors and email templates, SLA targets, satisfaction surveys, custom fields, the API, webhooks and AI writing help.

Serving several clients? Clients can be organizations inside one workspace, where agents are counted once however many clients there are. A workspace per client gives each its own portal, mailboxes and branding, and its agents are counted in each.

### Option 2: Self-Hosting

Free and complete (AGPL-3.0): every feature, the ones the cloud sells as Professional too, with no levels and no limits. A managed installation is priced per installation.

```bash
git clone https://github.com/Hyzokaaa/open-helpdesk.git
cd open-helpdesk
cp .env.example .env
docker compose up -d
```

That's it. Open [localhost](http://localhost) for the app, API runs on port 3000.

Default admin: `admin@admin.com` / `admin1234` — change these in `.env` before going to production.

#### Updating (Docker)

```bash
git pull
docker compose pull
docker compose up -d
```

The database runs on PostgreSQL 19. Each PostgreSQL version keeps its data apart, so an install that started on an older one (17 or 18) has to move its database once: until then the `postgres` service does not start and its log says so, and nothing runs on an empty database. Move it with:

```bash
bash upgrade-postgres.sh
```

It stops the install, dumps the database into `backups/`, loads it into PostgreSQL 19, checks that every table has the same rows and starts everything again. The old data stays in the volume as a backup until you remove it; the script prints the command for that.

When the backend starts on a new version, the installation's administrators are told that it was updated (see [Update notices](#update-notices)).

### Option 3: Manual Deployment (without Docker)

Run without Docker on bare metal. No MinIO needed, attachments are stored on disk.

**Requirements:** Node.js 22+, PostgreSQL 15+, nginx.

#### Quick install (interactive script)

```bash
curl -fsSL https://raw.githubusercontent.com/Hyzokaaa/open-helpdesk/main/install.sh -o install.sh
bash install.sh
```

The script installs everything: backend, client, nginx config, and systemd service. It prompts for database credentials, hostname, and admin account.

You can also install backend and client separately with their own scripts:
- Backend: `curl -fsSL https://raw.githubusercontent.com/Hyzokaaa/open-helpdesk-backend/main/install.sh | bash`
- Client: `curl -fsSL https://raw.githubusercontent.com/Hyzokaaa/open-helpdesk-client/main/install.sh | bash`

#### Updating

```bash
bash update.sh                  # interactive
bash update.sh --release        # latest stable release (recommended)
bash update.sh --version 1.39.0 # a specific release
bash update.sh --experimental   # latest development work, before it is released
```

The experimental channel follows the development branch and may break. Joining it offers to back up the database first (in `/opt/open-helpdesk/backups/`; off unless you say yes), and the install stays on it until `--release` or `--version`. Going back warns when the database has changes the release does not know: restoring a backup from before is then the safe way back. If the server cannot verify GitLab's certificate (an internal network with its own proxy, for instance), `--experimental --insecure` skips that check for GitLab only; it is never remembered, so pass it every time, and only on a network you trust.

An install on the experimental channel can also update itself, as soon as new work lands on the development branch:

```bash
sudo bash autoupdate.sh --install      # check every 5 minutes (a systemd timer)
sudo bash /opt/open-helpdesk/.autoupdate/autoupdate.sh --pause    # hold updates (a demo, say); --resume lets them go on
sudo bash /opt/open-helpdesk/.autoupdate/autoupdate.sh --status   # what is deployed, what failed, what happened lately
sudo bash /opt/open-helpdesk/.autoupdate/autoupdate.sh --uninstall
```

New commits go out once the branch has been still for 10 minutes, so work pushed in several commits arrives together. Each one is built in a copy of its own first: if it does not build, nothing changes. Before migrations the database is copied to `/opt/open-helpdesk/backups/` (the last 5 copies are kept). If the backend does not answer `/health` after the update, the previous version comes back by itself, and a commit that failed is not tried again: the next one is. `journalctl -u openhelpdesk-backend-autoupdate` shows every step.

#### Update notices

The installation's administrators hear of every update by the ways each one chose in their notification settings (email, the app's bell, Matrix through the installation's bot), under *Update started*, *Update finished* and *Update failed*:

| What | `update.sh` | `autoupdate.sh` | Docker, or by hand |
|---|---|---|---|
| It starts (the app may not answer for a minute or two) | ✓ | ✓ | — |
| It is all in | ✓ once the backend answers | ✓ after the client | ✓ when the backend starts on a new version |
| It failed, and why | ✓ if the script stops halfway | ✓ does not build, database not copied, backend did not start (the previous one is back), web app not put in place | — |

Nothing has to be set. The scripts tell the backend running on the same server, at `POST /system/update-events` on its own port. The backend only takes that from the server itself (not through nginx) and with a token derived from `JWT_SECRET` in the backend's `.env`, which the scripts read. A backend from before 1.44.0 does not know these notices, and the first start of 1.44.0 or later only records its version: the notices begin with the update after that one. When neither the new backend nor the previous one comes back, nobody is there to send the notice: the script's log (`journalctl -u openhelpdesk-backend-autoupdate`) says so.

`autoupdate.sh` is copied when it is installed: to get a newer one (with these notices, say), download it and run `--install` again, as the first time.

From 1.41.0 on, mailbox and SMTP passwords and webhook secrets are saved encrypted, and the first start encrypts those saved before. An older version cannot read them: going back to a version before 1.41.0 means restoring a database backup from before the update, or typing those passwords again.

#### Manual step-by-step

<details>
<summary>Click to expand manual instructions</summary>

##### 1. Backend

```bash
git clone https://github.com/Hyzokaaa/open-helpdesk-backend.git /opt/open-helpdesk/backend
cd /opt/open-helpdesk/backend
npm install
npm run build
mkdir -p data/storage
```

Create a `.env` file (see [`.env.example`](https://github.com/Hyzokaaa/open-helpdesk-backend/blob/main/.env.example)):

```env
PORT=3000
DB_HOST=localhost
DB_PORT=5432
DB_NAME=open_helpdesk
DB_USER=postgres
DB_PASSWORD=your_db_password
DB_RUN_MIGRATIONS=true
JWT_SECRET=generate-a-long-random-string-here
FRONTEND_URL=https://helpdesk.yourcompany.com
ADMIN_EMAIL=admin@yourcompany.com
ADMIN_PASSWORD=change-this
STORAGE_PROVIDER=filesystem
STORAGE_PATH=/opt/open-helpdesk/backend/data/storage
```

Start the backend:

```bash
node dist/main
```

The first start creates the database and the admin user automatically.

**Run as a service (recommended):**

```ini
# /etc/systemd/system/openhelpdesk-backend.service
[Unit]
Description=Open Helpdesk Backend
After=postgresql.service network.target

[Service]
Type=simple
User=openhelpdesk
WorkingDirectory=/opt/open-helpdesk/backend
EnvironmentFile=/opt/open-helpdesk/backend/.env
ExecStart=/usr/bin/node dist/main
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
```

```bash
sudo useradd --system --no-create-home --shell /bin/false openhelpdesk
sudo chown -R openhelpdesk:openhelpdesk /opt/open-helpdesk/backend
sudo systemctl enable --now openhelpdesk-backend
```

##### 2. Frontend

```bash
git clone https://github.com/Hyzokaaa/open-helpdesk-client.git /opt/open-helpdesk/client
cd /opt/open-helpdesk/client
```

Create a `.env` file:

```env
VITE_API_URL=https://helpdesk.yourcompany.com/api
VITE_APP_NAME=Your Company Helpdesk
```

Build and deploy:

```bash
npm install
npm run build
sudo mkdir -p /var/www/openhelpdesk
sudo cp -r dist/* /var/www/openhelpdesk/
```

##### 3. Nginx

```nginx
server {
    listen 443 ssl;
    server_name helpdesk.yourcompany.com;

    ssl_certificate     /path/to/cert.pem;
    ssl_certificate_key /path/to/key.pem;

    root /var/www/openhelpdesk;
    index index.html;

    # Frontend (SPA)
    location / {
        try_files $uri $uri/ /index.html;
    }

    # Cache static assets
    location /assets {
        expires 1y;
        add_header Cache-Control "public, immutable";
    }

    # Backend API. HTTP/1.1 plus Upgrade/Connection let the live-updates socket
    # (/api/socket.io) switch to websocket; plain requests pass through unchanged.
    location /api/ {
        proxy_pass http://localhost:3000/;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection $http_connection;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

##### 4. Verify

Open `https://helpdesk.yourcompany.com` and log in with the admin credentials from your `.env`.

</details>

**Notes:**
- `STORAGE_PROVIDER=filesystem` stores attachments on disk, no S3/MinIO needed
- Email (SMTP) can be configured later from Admin > Settings in the UI
- For SSL, use Let's Encrypt with certbot: `sudo certbot --nginx -d helpdesk.yourcompany.com`
- To update: `git pull`, `npm install`, `npm run build`, restart the service

### Configuration

All settings are in `.env`. The defaults work out of the box for local use. For production, you should change:

| Variable | Description |
|----------|-------------|
| `JWT_SECRET` | Secret key for authentication tokens |
| `SESSION_TTL_HOURS` / `SESSION_REMEMBER_TTL_DAYS` | How long a sign-in lasts, without and with "Keep me signed in" (default: 24 hours / 30 days). With "Keep me signed in", the session also opens the workspaces' custom domains without asking for the password again |
| `SESSION_ACCESS_TOKEN_EXPIRATION` | Lifetime of access tokens, renewed silently while a session lasts (default: `15m`) |
| `API_TOKEN_EXCHANGE_EXPIRATION` | Lifetime of tokens the API token exchange issues to integrations (default: `1d`; formerly `JWT_EXPIRATION`, still read) |
| `ADMIN_EMAIL` / `ADMIN_PASSWORD` | First system administrator: required on the first start, ignored once there is one (change them in the app) |
| `ALLOW_PRIVATE_NETWORK_URLS` | Set to `false` when workspaces you do not trust use the installation: webhooks and a workspace's own Matrix server may then not point at the private network, so nobody can make the server call your internal network through them. Leave it empty (default) when your Matrix server or webhooks live there. The installation's own settings are never limited |
| `SECRETS_ENCRYPTION_KEY` | Key for the secrets kept for other services: mailbox and SMTP passwords, webhook secrets and Matrix bot tokens (optional). Without it the key is derived from `JWT_SECRET`, and changing `JWT_SECRET` means typing those passwords and connecting the bots again. Set it to your current `JWT_SECRET` value to keep what is saved readable and be free to change `JWT_SECRET` later |
| `DB_PASSWORD` | Database password |
| `EMAIL_PROVIDER` | Email provider: `resend`, `smtp`, or `postmark` |
| `EMAIL_API_KEY` | API key for Resend (if using Resend provider) |
| `SMTP_*` | SMTP server for notifications (if using SMTP provider) |
| `FRONTEND_URL` | Public URL of your deployment. Custom domains pick up the session of this address |
| `CUSTOM_DOMAIN_CNAME_TARGET` | Only if workspaces use their own domain: a host of yours that resolves to this server (e.g. `domains.yourcompany.com`). Workspaces point their domain's CNAME to it, the Verify button checks it, and a daily check warns their admins when a domain stops pointing here. Without it, domains can only be added by a system admin, who skips the DNS check |
| `VITE_API_URL` | Backend URL the client connects to |
| `VITE_APP_NAME` | App name shown in the UI (default: `Open`) |
| `VITE_APP_SUBTITLE` | Subtitle shown below the name (default: `Helpdesk`) |

See [`.env.example`](.env.example) for all available options.

### Email-to-Ticket (optional)

Let your customers create tickets by sending an email. Works with any mail server via IMAP polling — no webhooks or special server configuration needed.

1. Create a dedicated email account (e.g. `support@yourcompany.com`) with any provider (Gmail, Outlook, your own mail server)
2. Go to **Workspace Settings → Email → Email addresses → Add address** and enter the IMAP credentials
3. Send a test email to that address — a ticket should appear in your dashboard

Everything is configured from the UI. No environment variables needed.

**Features per mailbox:**
- **Address filtering** — Process only emails sent to the mailbox address, or to it and its aliases
- **Encryption** — TLS (validate certificate), TLS (allow self-signed), or None
- **Auto-reply** — Toggle automatic confirmation emails when tickets are created from inbound email
- **Pause / Resume** — Temporarily stop polling without deleting the mailbox
- **Import** — Import all existing emails from the mailbox as tickets

> **Gmail users:** You need an [App Password](https://myaccount.google.com/apppasswords), not your regular password. Enable 2-Step Verification first.

> **How replies work:** When a ticket is created from email, the system adds threading headers so the customer can reply directly to the notification email and their reply becomes a comment on the ticket.

---

### HTTPS / Reverse Proxy

If you're running behind a reverse proxy (nginx, Caddy, etc.) with HTTPS, you need to proxy both the client and the backend API. Example nginx config:

```nginx
server {
    listen 443 ssl;
    server_name helpdesk.example.com;

    ssl_certificate     /path/to/cert.pem;
    ssl_certificate_key /path/to/key.pem;

    # Frontend
    location / {
        proxy_pass http://localhost:80;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    # Backend API. HTTP/1.1 plus Upgrade/Connection let the live-updates socket
    # (/api/socket.io) switch to websocket; plain requests pass through unchanged.
    location /api/ {
        proxy_pass http://localhost:3000/;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection $http_connection;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

Then set your `.env` accordingly:

```env
FRONTEND_URL=https://helpdesk.example.com
VITE_API_URL=https://helpdesk.example.com/api
```

> **Note:** The trailing slash in `proxy_pass http://localhost:3000/` is important — it strips the `/api/` prefix so the backend receives the correct paths.

### Embed in Your Product (Token Exchange)

You can integrate Open Helpdesk into your own application so your users access the helpdesk without a separate login. This works by exchanging a user's identity from your system for an Open Helpdesk JWT.

#### 1. Create an API key

Go to **Workspace Settings → Integrations → API Keys** and create a key with the **Token exchange (SSO)** scope (`auth:exchange`).

#### 2. Add one endpoint to your backend

When your user needs to access the helpdesk, your backend calls Open Helpdesk to get a JWT:

```javascript
// Your backend (Express, NestJS, Django, Rails, etc.)
app.get('/api/helpdesk-token', auth, async (req, res) => {
  const response = await fetch('https://your-helpdesk-api/api/v1/auth/exchange', {
    method: 'POST',
    headers: {
      'Authorization': 'Bearer ohd_your_api_key',
      'Content-Type': 'application/json',
    },
    body: JSON.stringify({
      email: req.user.email,
      firstName: req.user.firstName,
      lastName: req.user.lastName,
      role: 'agent', // agent, admin, supervisor, or reporter
    }),
  });
  const { accessToken } = await response.json();
  res.json({ token: accessToken });
});
```

#### 3. Use the token in the frontend

```javascript
// Your frontend
const { token } = await fetch('/api/helpdesk-token').then(r => r.json());
localStorage.setItem('access_token', token);
window.location.href = '/helpdesk'; // Your Open Helpdesk client deployment
```

**What happens:**
- If the user doesn't exist in Open Helpdesk, they are automatically created and added to the workspace
- If they already exist, a new JWT is issued
- The user never sees an Open Helpdesk login screen

**Request:**
```
POST /api/v1/auth/exchange
Authorization: Bearer ohd_your_api_key
Content-Type: application/json

{
  "email": "user@company.com",
  "firstName": "Jane",
  "lastName": "Doe",
  "role": "agent"       // optional, defaults to "agent"
}
```

**Response:**
```json
{
  "accessToken": "eyJhbG...",
  "user": { "id": "01J...", "email": "user@company.com" }
}
```

## Architecture

The backend follows clean architecture with strict layer separation:

```
src/
  <module>/
    domain/          # Entities, repositories (interfaces), services (business logic)
    application/     # Commands and queries (use case orchestration)
    infrastructure/  # Controllers, TypeORM models, repository implementations
```

- **Domain services** contain all business logic — no framework dependencies
- **Commands/Queries** orchestrate use cases — no entity mutation, no framework imports
- **Controllers** are pure wiring — inject dependencies, instantiate commands, return results

## Contributing

Contributions are welcome! Open Helpdesk is licensed under [AGPL-3.0](LICENSE), which means:

- You can use, modify, and self-host freely
- If you offer a modified version as a service, you must publish your changes
- The copyright holder can grant commercial exceptions

To contribute:

1. Fork the relevant repository (backend or client)
2. Create a feature branch
3. Follow the architecture conventions described above
4. Submit a pull request

## License

[AGPL-3.0](LICENSE) © 2026 Luis Miguel (Hyzokaaa)
