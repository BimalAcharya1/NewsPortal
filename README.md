# Nepal News Portal

Laravel 12, PostgreSQL, React, Bootstrap 5, and WebRTC news portal.

## Start the application

Requirements:

- PHP 8.2+ with `pdo_pgsql` and `pgsql`
- Composer
- Node.js and npm
- PostgreSQL

Create a PostgreSQL database named `newsportal`, configure `backend\.env`,
and start PostgreSQL. Double-click `Start NewsPortal.bat` in the project root.

The launcher restarts stopped or terminated services, reuses services that are
already running, installs dependencies when needed, prepares Laravel, waits for
the application to become ready, and opens the main application. NewsPortal uses
separate ports so it can run alongside SahyogCare.

| Application | Address |
| --- | --- |
| Newsroom | http://localhost:5176 |
| Public site | http://localhost:3001 |
| API | http://localhost:8001 |
| Signalling server | ws://localhost:6002 |

To stop the application, close each service window or press `Ctrl+C` in it.

You can click the launcher again after stopping or terminating the app. It
starts any missing services and reopens the newsroom.

## Default accounts

| Role | Email | Password |
| --- | --- | --- |
| Admin | admin@newsportal.test | Admin@123 |
| Editor | editor@newsportal.test | Editor@123 |
| Journalist | reporter@newsportal.test | Reporter@123 |
