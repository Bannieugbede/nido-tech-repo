#!/usr/bin/env bash

set -e

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo " Moodle Course Seed — 10 Demo Courses"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

docker compose exec -T php php -r '
define("CLI_SCRIPT", true);
require_once("/var/www/html/config.php");
require_once($CFG->dirroot . "/course/lib.php");

global $DB;

$categories = [
    [
        "name" => "AI & Data",
        "description" => "Practical AI, analytics, and automation programmes built for modern teams.",
    ],
    [
        "name" => "Product & Design",
        "description" => "Design, product strategy, and service delivery training for digital teams.",
    ],
    [
        "name" => "Business & Leadership",
        "description" => "Leadership, finance, and growth programmes for decision makers.",
    ],
    [
        "name" => "Marketing & Growth",
        "description" => "Brand, acquisition, and content programmes for growth-focused organisations.",
    ],
    [
        "name" => "Workforce Development",
        "description" => "Career, facilitation, and workplace learning programmes for talent development.",
    ],
];

$courses = [
    [
        "category" => "AI & Data",
        "shortname" => "NIDOL-AI-101",
        "fullname" => "AI Foundations for Business Leaders",
        "summary" => "<p>Build a clear understanding of AI use cases, governance, and adoption strategy for business teams.</p>",
        "weeks" => 6,
    ],
    [
        "category" => "AI & Data",
        "shortname" => "NIDOL-DATA-201",
        "fullname" => "Data Analytics with Python",
        "summary" => "<p>Learn practical data cleaning, analysis, and dashboard storytelling using Python workflows.</p>",
        "weeks" => 8,
    ],
    [
        "category" => "Product & Design",
        "shortname" => "NIDOL-PROD-110",
        "fullname" => "Product Management Sprint",
        "summary" => "<p>Move from problem discovery to roadmap decisions with lightweight product management rituals.</p>",
        "weeks" => 5,
    ],
    [
        "category" => "Product & Design",
        "shortname" => "NIDOL-UX-120",
        "fullname" => "UX Research and Service Design",
        "summary" => "<p>Learn how to run interviews, map journeys, and translate findings into better services.</p>",
        "weeks" => 6,
    ],
    [
        "category" => "Business & Leadership",
        "shortname" => "NIDOL-LEAD-210",
        "fullname" => "Strategic Leadership for Growth",
        "summary" => "<p>Strengthen communication, delegation, and execution systems for scaling teams.</p>",
        "weeks" => 7,
    ],
    [
        "category" => "Business & Leadership",
        "shortname" => "NIDOL-FIN-220",
        "fullname" => "Finance for Founders and Operators",
        "summary" => "<p>Understand budgets, unit economics, runway, and the financial metrics that guide healthy growth.</p>",
        "weeks" => 4,
    ],
    [
        "category" => "Marketing & Growth",
        "shortname" => "NIDOL-MKT-130",
        "fullname" => "Digital Marketing Performance Lab",
        "summary" => "<p>Plan, launch, and optimise campaigns across paid, organic, and lifecycle channels.</p>",
        "weeks" => 6,
    ],
    [
        "category" => "Marketing & Growth",
        "shortname" => "NIDOL-BRAND-140",
        "fullname" => "Brand Storytelling for African Markets",
        "summary" => "<p>Craft messaging and campaigns that connect locally while staying strategically consistent.</p>",
        "weeks" => 5,
    ],
    [
        "category" => "Workforce Development",
        "shortname" => "NIDOL-LXD-230",
        "fullname" => "Instructional Design for Workplace Learning",
        "summary" => "<p>Design engaging learning journeys, assessments, and facilitator guides for workforce upskilling.</p>",
        "weeks" => 8,
    ],
    [
        "category" => "Workforce Development",
        "shortname" => "NIDOL-CAREER-240",
        "fullname" => "Career Transition Playbook",
        "summary" => "<p>Build a job-search and positioning strategy for high-confidence role transitions.</p>",
        "weeks" => 4,
    ],
];

$categoryids = [];

foreach ($categories as $categorydata) {
    $existing = $DB->get_record("course_categories", [
        "name" => $categorydata["name"],
        "parent" => 0,
    ]);

    if ($existing) {
        $categoryids[$categorydata["name"]] = (int) $existing->id;
        echo "✓ Category exists: {$categorydata["name"]}\n";
        continue;
    }

    $created = \core_course_category::create((object) [
        "name" => $categorydata["name"],
        "description" => $categorydata["description"],
        "descriptionformat" => FORMAT_HTML,
        "parent" => 0,
    ]);

    $categoryids[$categorydata["name"]] = (int) $created->id;
    echo "+ Category created: {$categorydata["name"]}\n";
}

$createdcount = 0;

foreach ($courses as $index => $coursedata) {
    if ($DB->record_exists("course", ["shortname" => $coursedata["shortname"]])) {
        echo "✓ Course exists: {$coursedata["fullname"]}\n";
        continue;
    }

    $startdate = strtotime("+" . ($index + 1) . " days");
    $enddate = strtotime("+" . ($index + 1 + ($coursedata["weeks"] * 7)) . " days");

    create_course((object) [
        "category" => $categoryids[$coursedata["category"]],
        "shortname" => $coursedata["shortname"],
        "fullname" => $coursedata["fullname"],
        "summary" => $coursedata["summary"],
        "summaryformat" => FORMAT_HTML,
        "format" => "topics",
        "numsections" => 4,
        "visible" => 1,
        "enablecompletion" => 1,
        "startdate" => $startdate,
        "enddate" => $enddate,
        "lang" => "en",
    ]);

    $createdcount++;
    echo "+ Course created: {$coursedata["fullname"]}\n";
}

echo "Seed complete. New courses created: {$createdcount}\n";
'

echo "✓ Moodle course seed complete."
