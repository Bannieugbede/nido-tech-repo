# NIDOL LMS Platform

Enterprise **Moodle 4.5 LTS** Learning Management System for **NIDOL
Digital Learning Academy**.

This repository provides a **Docker‑based development environment** that
allows developers to spin up the entire LMS stack locally in minutes
with **one command**.

The environment includes:

-   Moodle LMS
-   Nginx
-   PHP‑FPM
-   PostgreSQL
-   Redis
-   Cron worker for scheduled tasks
-   Docker volumes for high‑performance filesystem access

------------------------------------------------------------------------

# Tech Stack

  Component        Version
  ---------------- ---------------
  Moodle           4.5 LTS
  PHP              8.1 (PHP‑FPM)
  PostgreSQL       14
  Redis            7
  Nginx            1.24
  Docker           Latest
  Docker Compose   v2

------------------------------------------------------------------------

# Architecture Overview

Browser\
↓\
Nginx\
↓\
PHP‑FPM\
↓\
Moodle Core\
↓\
PostgreSQL\
↓\
Redis Cache

A separate **Cron container** runs Moodle scheduled tasks every minute.

------------------------------------------------------------------------

# Repository Structure

    nidol-lms
    │
    ├ docker/
    │   ├ nginx/
    │   ├ php/
    │
    ├ docs/
    ├ scripts/
    │   └ bootstrap.sh
    │
    ├ docker-compose.yml
    ├ .env.example
    ├ .gitignore
    ├ Makefile
    ├ README.md
    │
    └ plugins/
        ├ themes/
        └ local/

------------------------------------------------------------------------

# Prerequisites

Install the following before starting:

-   Docker Desktop
-   Git

Recommended:

-   VS Code
-   Dev Containers extension
-   Docker extension for VS Code

------------------------------------------------------------------------

# One‑Command Setup (Recommended)

Run:

    make setup

This automatically:

-   clones Moodle core
-   installs Moodle
-   seeds 10 demo courses across multiple categories
-   builds Docker containers
-   configures Redis caching
-   enables developer debugging
-   starts cron worker

Then open:

    http://lms.localhost

------------------------------------------------------------------------

# Default Development Credentials

  Field      Value
  ---------- -------------------
  Username   admin
  Password   Admin123!
  Email      admin@example.com

⚠️ For development only.

------------------------------------------------------------------------

# Developer Commands

Start environment

    make up

Stop environment

    make down

Rebuild containers

    make build

View logs

    make logs

Run Moodle cron

    make cron

Clear Moodle cache

    make cache

Seed demo courses

    make seed-courses

Access container shell

    make shell

Access PostgreSQL

    make db

------------------------------------------------------------------------

# Diagnostics

    make doctor

Checks Docker, containers, PostgreSQL, Redis, and Moodle CLI.

------------------------------------------------------------------------

# Reset Environment

    make reset

Removes containers, volumes, Moodle core and reinstalls the environment.

------------------------------------------------------------------------

# Services

  Service    Purpose
  ---------- -----------------
  nginx      Web server
  php        PHP runtime
  postgres   Database
  redis      Cache
  cron       Scheduled tasks

------------------------------------------------------------------------

# Dev Environment Tools

## Dev Container

Open project in VS Code and select **Reopen in Container**.

## Pre‑commit Hooks

Activate with:

    git config core.hooksPath .githooks

## EditorConfig

Ensures consistent formatting across editors.

------------------------------------------------------------------------

# Troubleshooting

Restart containers

    docker compose restart

Full rebuild

    docker compose down
    docker compose up -d --build

Clear cache

    make cache

------------------------------------------------------------------------

# License

Maintained for **NIDOL Digital Learning Academy**.
