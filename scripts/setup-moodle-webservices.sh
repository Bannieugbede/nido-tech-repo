#!/usr/bin/env bash
# scripts/setup-moodle-webservices.sh
#
# Fully automates all Moodle Web Services configuration:
#   1. Enables Web Services globally
#   2. Enables the REST protocol
#   3. Creates the nidol_website_api external service
#   4. Adds all required web service functions
#   5. Creates a dedicated API user
#   6. Generates a token for that user
#   7. Writes the token back to .env so Next.js gets it automatically
#
# Called by bootstrap.sh — safe to run multiple times (idempotent).

set -e

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo " Moodle Web Services — Automated Setup"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Load .env so we can read Moodle credentials
set -a
source .env
set +a

# All functions we need on the nidol_website_api service
WS_FUNCTIONS=(
  core_user_get_users
  core_user_create_users
  core_user_update_users
  core_user_get_users_by_field
  core_course_get_courses
  core_course_get_categories
  core_course_get_contents
  core_course_search_courses
  core_enrol_get_users_courses
  core_enrol_get_enrolled_users
  enrol_self_enrol_user
  gradereport_user_get_grade_items
  core_completion_get_course_completion_status
  core_completion_get_activities_completion_status
  core_files_get_files
)

echo "→ Enabling Web Services and REST protocol..."

docker compose exec -T php php -r '
define("CLI_SCRIPT", true);

// Bootstrap Moodle.
$_SERVER["HTTP_HOST"] = "lms.localhost";
$_SERVER["SCRIPT_FILENAME"] = "/var/www/html/webservice/rest/server.php";

require_once("/var/www/html/config.php");

// Enable web services globally
set_config("enablewebservices", 1);

// Enable REST protocol
$protocols = get_config("core", "webserviceprotocols");
$protocolList = empty($protocols) ? [] : explode(",", $protocols);
if (!in_array("rest", $protocolList)) {
    $protocolList[] = "rest";
    set_config("webserviceprotocols", implode(",", $protocolList));
}

// Allow users to generate tokens
set_config("enablewebservices", 1);

echo "Web Services and REST protocol enabled.\n";
'

echo "→ Creating external service and adding functions..."

# Build the PHP function list as a PHP array literal
FUNC_LIST=""
for fn in "${WS_FUNCTIONS[@]}"; do
  FUNC_LIST="${FUNC_LIST}\"${fn}\","
done
# Remove trailing comma
FUNC_LIST="${FUNC_LIST%,}"

docker compose exec -T php php -r "
define(\"CLI_SCRIPT\", true);
\$_SERVER[\"HTTP_HOST\"] = \"lms.localhost\";
require_once(\"/var/www/html/config.php\");
require_once(\$CFG->libdir . \"/externallib.php\");

global \$DB;

\$serviceName      = \"NIDOL Website API\";
\$serviceShortName = \"nidol_website_api\";

// Check if service already exists
\$existing = \$DB->get_record(\"external_services\", [\"shortname\" => \$serviceShortName]);

if (!\$existing) {
    \$serviceId = \$DB->insert_record(\"external_services\", [
        \"name\"            => \$serviceName,
        \"shortname\"       => \$serviceShortName,
        \"enabled\"         => 1,
        \"restrictedusers\" => 0,
        \"downloadfiles\"   => 1,
        \"uploadfiles\"     => 0,
        \"timecreated\"     => time(),
        \"timemodified\"    => time(),
    ]);
    echo \"Created external service (id=\$serviceId).\n\";
} else {
    \$serviceId = \$existing->id;
    echo \"External service already exists (id=\$serviceId).\n\";
}

// Add functions to the service (skip if already added)
\$functions = [${FUNC_LIST}];

foreach (\$functions as \$fname) {
    \$exists = \$DB->get_record(\"external_services_functions\", [
        \"externalserviceid\" => \$serviceId,
        \"functionname\"      => \$fname,
    ]);
    if (!\$exists) {
        \$DB->insert_record(\"external_services_functions\", [
            \"externalserviceid\" => \$serviceId,
            \"functionname\"      => \$fname,
        ]);
        echo \"  + Added function: \$fname\n\";
    } else {
        echo \"  ✓ Already present: \$fname\n\";
    }
}

echo \"All functions configured.\n\";
"

echo "→ Creating nidol_api service user..."

docker compose exec -T php php -r "
define(\"CLI_SCRIPT\", true);
\$_SERVER[\"HTTP_HOST\"] = \"lms.localhost\";
require_once(\"/var/www/html/config.php\");
require_once(\$CFG->dirroot . \"/user/lib.php\");

global \$DB, \$CFG;

\$username = \"nidol_api\";
\$existing = \$DB->get_record(\"user\", [\"username\" => \$username, \"deleted\" => 0]);

if (!\$existing) {
    \$user                  = new stdClass();
    \$user->auth            = \"manual\";
    \$user->confirmed       = 1;
    \$user->policyagreed    = 1;
    \$user->mnethostid      = \$CFG->mnet_localhost_id;
    \$user->username        = \$username;
    \$user->password        = hash_internal_user_password(\"NidolApiKey2025!\");
    \$user->firstname       = \"NIDOL\";
    \$user->lastname        = \"API\";
    \$user->email           = \"api@nidol.ng\";
    \$user->city            = \"Lagos\";
    \$user->country         = \"NG\";
    \$userId = user_create_user(\$user, false, false);
    echo \"Created nidol_api user (id=\$userId).\n\";

    // Assign site admin role so the service token has full access
    \$context = context_system::instance();
    \$adminRole = \$DB->get_record(\"role\", [\"shortname\" => \"manager\"]);
    if (\$adminRole) {
        role_assign(\$adminRole->id, \$userId, \$context->id);
        echo \"Assigned manager role to nidol_api.\n\";
    }
} else {
    echo \"nidol_api user already exists (id=\$existing->id).\n\";
}
"

echo "→ Granting Moodle web service capabilities..."

docker compose exec -T php php -r "
define(\"CLI_SCRIPT\", true);
\$_SERVER[\"HTTP_HOST\"] = \"lms.localhost\";
require_once(\"/var/www/html/config.php\");
require_once(\$CFG->libdir . \"/accesslib.php\");

global \$DB;

\$context = context_system::instance();
\$managerRole = \$DB->get_record(\"role\", [\"shortname\" => \"manager\"]);
\$authenticatedRole = \$DB->get_record(\"role\", [\"shortname\" => \"user\"]);

foreach ([\$managerRole, \$authenticatedRole] as \$role) {
    if (!\$role) {
        continue;
    }

    assign_capability(\"webservice/rest:use\", CAP_ALLOW, \$role->id, \$context->id, true);
    assign_capability(\"moodle/webservice:createtoken\", CAP_ALLOW, \$role->id, \$context->id, true);
    echo \"Granted web service capabilities to role {\$role->shortname}.\n\";
}
"

echo "→ Generating API token..."

MOODLE_API_TOKEN=$(docker compose exec -T php php -r "
define(\"CLI_SCRIPT\", true);
\$_SERVER[\"HTTP_HOST\"] = \"lms.localhost\";
require_once(\"/var/www/html/config.php\");
require_once(\$CFG->libdir . \"/externallib.php\");

global \$DB;

\$username       = \"nidol_api\";
\$serviceShortName = \"nidol_website_api\";

\$user    = \$DB->get_record(\"user\",             [\"username\" => \$username, \"deleted\" => 0], \"*\", MUST_EXIST);
\$service = \$DB->get_record(\"external_services\", [\"shortname\" => \$serviceShortName], \"*\", MUST_EXIST);

// Check for existing valid token
\$existing = \$DB->get_record(\"external_tokens\", [
    \"userid\"            => \$user->id,
    \"externalserviceid\" => \$service->id,
    \"tokentype\"         => EXTERNAL_TOKEN_PERMANENT,
]);

if (\$existing) {
    echo \$existing->token;
} else {
    \$context = context_system::instance();
    \$token = \core_external\util::generate_token(
        EXTERNAL_TOKEN_PERMANENT,
        \$service,
        \$user->id,
        \$context
    );
    echo \$token;
}
" 2>/dev/null | tr -d '[:space:]')

if [ -z "$MOODLE_API_TOKEN" ]; then
  echo "❌ Failed to generate token. Check Moodle logs: make logs"
  exit 1
fi

if [[ "$MOODLE_API_TOKEN" == Fatal* ]]; then
  echo "❌ Token generation returned a PHP fatal error."
  exit 1
fi

echo "✅ Token generated: ${MOODLE_API_TOKEN:0:8}••••••••"

echo "→ Writing MOODLE_API_TOKEN to .env..."

if grep -q "^MOODLE_API_TOKEN=" .env; then
  # Replace existing line (macOS & Linux compatible)
  if [[ "$OSTYPE" == "darwin"* ]]; then
    sed -i '' "s|^MOODLE_API_TOKEN=.*|MOODLE_API_TOKEN=${MOODLE_API_TOKEN}|" .env
  else
    sed -i "s|^MOODLE_API_TOKEN=.*|MOODLE_API_TOKEN=${MOODLE_API_TOKEN}|" .env
  fi
else
  echo "MOODLE_API_TOKEN=${MOODLE_API_TOKEN}" >> .env
fi

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo " ✅ Moodle Web Services configured"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "  Service:  nidol_website_api"
echo "  API User: nidol_api"
echo "  Token:    ${MOODLE_API_TOKEN:0:8}••••••••  (written to .env)"
echo ""
echo "  Quick test:"
echo "  curl -s 'http://lms.localhost/webservice/rest/server.php' \\"
echo "    -d 'wstoken=${MOODLE_API_TOKEN}&wsfunction=core_course_get_courses&moodlewsrestformat=json'"
echo ""
