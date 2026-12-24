#!/usr/bin/env bash
# ==============================================================================
# EX294 Mock Exam Automated Evaluation Script (Supports mock1 & mock2)
# Usage:
#   ./eval-ex294.sh mock1
#   ./eval-ex294.sh mock2
#   MOCK=mock2 ./eval-ex294.sh
# ==============================================================================

set -u

MOCK="${1:-${MOCK:-}}"
if [[ "$MOCK" != "mock1" && "$MOCK" != "mock2" ]]; then
  echo "Usage: $0 {mock1|mock2}"
  exit 1
fi

# ------------------------------------------------------------------------------
# Environment & Inventory Configuration
# ------------------------------------------------------------------------------
ANSIBLE_DIR="/home/student/ansible"
DEV_HOSTS=("node1.lab.example.com" "node2.lab.example.com")
TEST_HOSTS=("node3.lab.example.com")
BALANCER_HOSTS=("node4.lab.example.com")
PROD_HOSTS=("node5.lab.example.com")
ALL_NODES=("node1.lab.example.com" "node2.lab.example.com" "node3.lab.example.com" "node4.lab.example.com" "node5.lab.example.com")
REMOTE_USER="devops"
SSH_OPTS="-o StrictHostKeyChecking=no -o ConnectTimeout=5 -o BatchMode=yes"

# ------------------------------------------------------------------------------
# Colors & Counters
# ------------------------------------------------------------------------------
GREEN="\033[0;32m"
RED="\033[0;31m"
YELLOW="\033[1;33m"
CYAN="\033[0;36m"
RESET="\033[0m"

PASS_COUNT=0
FAIL_COUNT=0
TOTAL_CHECKS=0

pass() {
  ((PASS_COUNT++))
  ((TOTAL_CHECKS++))
  echo -e "  [${GREEN}PASS${RESET}] $1"
}

fail() {
  ((FAIL_COUNT++))
  ((TOTAL_CHECKS++))
  echo -e "  [${RED}FAIL${RESET}] $1"
}

section() {
  echo -e "\n${CYAN}=== $1 ===${RESET}"
}

remote_cmd() {
  local host="$1"
  local cmd="$2"
  ssh $SSH_OPTS "${REMOTE_USER}@${host}" "sudo bash -c $(printf '%q' "$cmd")" 2>/dev/null
}

# ------------------------------------------------------------------------------
# Mock-Specific Task Definitions
# ------------------------------------------------------------------------------
if [[ "$MOCK" == "mock1" ]]; then
  REPO_YML="repo.yml"
  ROLE_NAME="webserver"
  NEWROLE_YML="newrole.yml"
  PACKAGES_YML="packages.yml"
  HWREPORT_YML="hwreport.yml"
  DEV_TEST_PKGS=("php" "mariadb")
  PROD_GROUP_CHECK="rpm -q rpm-build"
  PROD_GROUP_LABEL="RPM Development Tools (rpm-build)"
  HWREPORT_KEYS=("HOST=" "MEMORY=" "BIOS=" "DISK_SIZE_SDA=" "DISK_SIZE_SDB=")
  HWREPORT_NONE="None"
else
  REPO_YML="software-repo.yml"
  ROLE_NAME="apache"
  NEWROLE_YML="web_role.yml"
  PACKAGES_YML="software.yml"
  HWREPORT_YML="hardware.yml"
  DEV_TEST_PKGS=("php" "mariadb-server")
  PROD_GROUP_CHECK="rpm -q gcc make || dnf group list --installed 2>/dev/null | grep -qi 'Development Tools'"
  PROD_GROUP_LABEL="Development Tools"
  HWREPORT_KEYS=("HOSTNAME=" "MEMORY=" "CPU=" "DISK_SIZE_SDA=" "DISK_SIZE_SDB=")
  HWREPORT_NONE="NONE"
fi

echo -e "${CYAN}==============================================================${RESET}"
echo -e "${CYAN}   EX294 (${MOCK^^}) AUTOMATED EVALUATION REPORT               ${RESET}"
echo -e "${CYAN}   Control Dir : ${ANSIBLE_DIR}                               ${RESET}"
echo -e "${CYAN}   Managed Nodes: ${ALL_NODES[*]}                             ${RESET}"
echo -e "${CYAN}==============================================================${RESET}"

# ------------------------------------------------------------------------------
# Q1: Configure Ansible Control Node (inventory & ansible.cfg)
# ------------------------------------------------------------------------------
section "Q1: Configure Ansible Control Node"
if [[ -f "${ANSIBLE_DIR}/inventory" ]]; then
  pass "inventory file exists at ${ANSIBLE_DIR}/inventory"
  for entry in "${ALL_NODES[@]}" "dev" "test" "balancers" "prod" "webservers"; do
    grep -q "$entry" "${ANSIBLE_DIR}/inventory" \
      && pass "inventory contains '${entry}'" \
      || fail "inventory missing '${entry}'"
  done
else
  fail "inventory file missing at ${ANSIBLE_DIR}/inventory"
fi

if [[ -f "${ANSIBLE_DIR}/ansible.cfg" ]]; then
  pass "ansible.cfg exists at ${ANSIBLE_DIR}/ansible.cfg"
  grep -Eq "inventory\s*=" "${ANSIBLE_DIR}/ansible.cfg" \
    && pass "ansible.cfg defines inventory" \
    || fail "ansible.cfg missing inventory setting"
  grep -Eq "roles_path\s*=" "${ANSIBLE_DIR}/ansible.cfg" \
    && pass "ansible.cfg defines roles_path" \
    || fail "ansible.cfg missing roles_path setting"
  grep -Eq "collections_path" "${ANSIBLE_DIR}/ansible.cfg" \
    && pass "ansible.cfg defines collections_path(s)" \
    || fail "ansible.cfg missing collections_path(s) setting"
else
  fail "ansible.cfg missing at ${ANSIBLE_DIR}/ansible.cfg"
fi

# ------------------------------------------------------------------------------
# Q2: Configure Software Repositories
# ------------------------------------------------------------------------------
section "Q2: Configure Software Repositories (${REPO_YML})"
[[ -f "${ANSIBLE_DIR}/${REPO_YML}" ]] && pass "${REPO_YML} exists" || fail "${REPO_YML} missing"
for h in "${ALL_NODES[@]}"; do
  remote_cmd "$h" "grep -rq 'baseosrepo' /etc/yum.repos.d/ && grep -rq 'appstreamrepo' /etc/yum.repos.d/" \
    && pass "${h}: baseosrepo & appstreamrepo configured" \
    || fail "${h}: missing baseosrepo or appstreamrepo in /etc/yum.repos.d/"
done

# ------------------------------------------------------------------------------
# Q3: Installing Collections (17.html)
# ------------------------------------------------------------------------------
section "Q3: Installing Collections (mycollections/requirements.yml)"
[[ -f "${ANSIBLE_DIR}/mycollections/requirements.yml" ]] \
  && pass "mycollections/requirements.yml exists" \
  || fail "mycollections/requirements.yml missing"
[[ -d "${ANSIBLE_DIR}/mycollections/ansible_collections/ansible/posix" ]] \
  && pass "ansible.posix collection installed" \
  || fail "ansible.posix collection missing"
[[ -d "${ANSIBLE_DIR}/mycollections/ansible_collections/community/general" ]] \
  && pass "community.general collection installed" \
  || fail "community.general collection missing"

# ------------------------------------------------------------------------------
# Q4: Install Roles from requirements.yml (3.html)
# ------------------------------------------------------------------------------
section "Q4: Install Roles (roles/requirements.yml)"
[[ -f "${ANSIBLE_DIR}/roles/requirements.yml" ]] \
  && pass "roles/requirements.yml exists" \
  || fail "roles/requirements.yml missing"
[[ -d "${ANSIBLE_DIR}/roles/balancer" ]] \
  && pass "role 'balancer' installed" \
  || fail "role 'balancer' missing"
[[ -d "${ANSIBLE_DIR}/roles/phpinfo" ]] \
  && pass "role 'phpinfo' installed" \
  || fail "role 'phpinfo' missing"

# ------------------------------------------------------------------------------
# Q5: Create & Run Web Role (4.html)
# ------------------------------------------------------------------------------
section "Q5: Web Role (${ROLE_NAME} & ${NEWROLE_YML})"
[[ -d "${ANSIBLE_DIR}/roles/${ROLE_NAME}" ]] \
  && pass "role directory roles/${ROLE_NAME} exists" \
  || fail "roles/${ROLE_NAME} missing"
[[ -f "${ANSIBLE_DIR}/${NEWROLE_YML}" ]] \
  && pass "${NEWROLE_YML} exists" \
  || fail "${NEWROLE_YML} missing"
for h in "${DEV_HOSTS[@]}"; do
  remote_cmd "$h" "rpm -q httpd && systemctl is-enabled httpd && systemctl is-active httpd" >/dev/null \
    && pass "${h}: httpd installed, enabled, and active" \
    || fail "${h}: httpd check failed"
  remote_cmd "$h" "firewall-cmd --list-services | grep -q http" \
    && pass "${h}: firewall allows http" \
    || fail "${h}: firewall missing http service"
  if curl -s --max-time 5 "http://${h}/" | grep -q "${h}"; then
    pass "${h}: index.html displays FQDN (${h})"
  else
    fail "${h}: index.html does not contain expected FQDN (${h})"
  fi
done

# ------------------------------------------------------------------------------
# Q6: Role Usage (5.html - roles.yml)
# ------------------------------------------------------------------------------
section "Q6: Role Usage (roles.yml)"
[[ -f "${ANSIBLE_DIR}/roles.yml" ]] && pass "roles.yml exists" || fail "roles.yml missing"
for h in "${BALANCER_HOSTS[@]}"; do
  RESP1=$(curl -s --max-time 5 "http://${h}/" || true)
  RESP2=$(curl -s --max-time 5 "http://${h}/" || true)
  if [[ -n "$RESP1" && "$RESP1" != "$RESP2" ]]; then
    pass "${h}: balancer alternates responses across requests"
  elif echo "$RESP1" | grep -qi "Welcome"; then
    pass "${h}: balancer responds (${RESP1:0:50}...)"
  else
    fail "${h}: balancer check failed"
  fi
done

# ------------------------------------------------------------------------------
# Q7: System Roles (6.html - timesync.yml vs selinux.yml)
# ------------------------------------------------------------------------------
if [[ "$MOCK" == "mock1" ]]; then
  section "Q7: System Roles - NTP (timesync.yml)"
  [[ -f "${ANSIBLE_DIR}/timesync.yml" ]] && pass "timesync.yml exists" || fail "timesync.yml missing"
  for h in "${ALL_NODES[@]}"; do
    remote_cmd "$h" "grep -q '172.25.254.254' /etc/chrony.conf && grep -q 'iburst' /etc/chrony.conf" \
      && pass "${h}: chrony configured with 172.25.254.254 iburst" \
      || fail "${h}: chrony missing 172.25.254.254 iburst"
  done
else
  section "Q7: System Roles - SELinux (selinux.yml)"
  [[ -f "${ANSIBLE_DIR}/selinux.yml" ]] && pass "selinux.yml exists" || fail "selinux.yml missing"
  for h in "${ALL_NODES[@]}"; do
    remote_cmd "$h" "getenforce | grep -qi '^Enforcing$'" \
      && pass "${h}: SELinux runtime mode is Enforcing" \
      || fail "${h}: SELinux runtime mode is not Enforcing"
    remote_cmd "$h" "grep -Eq '^SELINUX=enforcing' /etc/selinux/config && grep -Eq '^SELINUXTYPE=targeted' /etc/selinux/config" \
      && pass "${h}: /etc/selinux/config set to enforcing/targeted" \
      || fail "${h}: /etc/selinux/config missing enforcing or targeted"
  done
fi

# ------------------------------------------------------------------------------
# Q8: Install Packages on Multiple Groups (7.html)
# ------------------------------------------------------------------------------
section "Q8: Install Packages (${PACKAGES_YML})"
[[ -f "${ANSIBLE_DIR}/${PACKAGES_YML}" ]] && pass "${PACKAGES_YML} exists" || fail "${PACKAGES_YML} missing"
for h in "${DEV_HOSTS[@]}" "${TEST_HOSTS[@]}"; do
  PKG_LIST="${DEV_TEST_PKGS[*]}"
  remote_cmd "$h" "rpm -q ${PKG_LIST}" >/dev/null \
    && pass "${h}: ${PKG_LIST} installed" \
    || fail "${h}: missing one or more of: ${PKG_LIST}"
done
for h in "${PROD_HOSTS[@]}"; do
  remote_cmd "$h" "${PROD_GROUP_CHECK}" >/dev/null \
    && pass "${h}: ${PROD_GROUP_LABEL} installed" \
    || fail "${h}: ${PROD_GROUP_LABEL} missing"
done

# ------------------------------------------------------------------------------
# Q9: Creating Link Directory (8.html - webcontent.yml)
# ------------------------------------------------------------------------------
section "Q9: Creating Link Directory (webcontent.yml)"
[[ -f "${ANSIBLE_DIR}/webcontent.yml" ]] && pass "webcontent.yml exists" || fail "webcontent.yml missing"
for h in "${DEV_HOSTS[@]}"; do
  remote_cmd "$h" "test -d /webdev && test \"\$(stat -c '%G' /webdev)\" = 'devops' && test \"\$(stat -c '%a' /webdev)\" = '2775'" \
    && pass "${h}: /webdev owned by devops with mode 2775 (SGID)" \
    || fail "${h}: /webdev group or permission check failed (expected devops / 2775)"
  remote_cmd "$h" "test -L /var/www/html/webdev" \
    && pass "${h}: /var/www/html/webdev symlink exists" \
    || fail "${h}: /var/www/html/webdev symlink missing"
  remote_cmd "$h" "grep -q 'Development' /webdev/index.html" \
    && pass "${h}: /webdev/index.html contains 'Development'" \
    || fail "${h}: /webdev/index.html missing 'Development'"
done

# ------------------------------------------------------------------------------
# Q10: Configuring a Variable File (9.html - secret.yml & pass.txt)
# ------------------------------------------------------------------------------
section "Q10: Variable File (secret.yml & pass.txt)"
[[ -f "${ANSIBLE_DIR}/pass.txt" ]] && pass "pass.txt exists" || fail "pass.txt missing"
if [[ -f "${ANSIBLE_DIR}/secret.yml" ]]; then
  head -n1 "${ANSIBLE_DIR}/secret.yml" | grep -q "^\$ANSIBLE_VAULT" \
    && pass "secret.yml is encrypted with ansible-vault" \
    || fail "secret.yml is NOT encrypted"
  if [[ -f "${ANSIBLE_DIR}/pass.txt" ]]; then
    DECRYPTED=$(ansible-vault view --vault-password-file="${ANSIBLE_DIR}/pass.txt" "${ANSIBLE_DIR}/secret.yml" 2>/dev/null || true)
    if echo "$DECRYPTED" | grep -q "lammgr" && echo "$DECRYPTED" | grep -q "lamdev"; then
      pass "secret.yml decrypts with pass.txt and contains lammgr/lamdev"
    else
      fail "secret.yml failed decryption with pass.txt or missing expected values"
    fi
  fi
else
  fail "secret.yml missing"
fi

# ------------------------------------------------------------------------------
# Q11: Create Users and Groups (10.html - users.yml)
# ------------------------------------------------------------------------------
section "Q11: Create Users and Groups (users.yml)"
[[ -f "${ANSIBLE_DIR}/users.yml" ]] && pass "users.yml exists" || fail "users.yml missing"
for h in "${DEV_HOSTS[@]}" "${TEST_HOSTS[@]}"; do
  remote_cmd "$h" "getent group development >/dev/null" \
    && pass "${h}: group 'development' exists" \
    || fail "${h}: group 'development' missing"
done
for h in "${TEST_HOSTS[@]}"; do
  remote_cmd "$h" "getent group management >/dev/null" \
    && pass "${h}: group 'management' exists" \
    || fail "${h}: group 'management' missing"
done

# ------------------------------------------------------------------------------
# Q12: Hardware Report (11.html - hwreport.yml vs hardware.yml)
# ------------------------------------------------------------------------------
section "Q12: Hardware Report (${HWREPORT_YML})"
[[ -f "${ANSIBLE_DIR}/${HWREPORT_YML}" ]] && pass "${HWREPORT_YML} exists" || fail "${HWREPORT_YML} missing"
for h in "${ALL_NODES[@]}"; do
  KEY_CHECK="test -f /root/hwreport.txt"
  for k in "${HWREPORT_KEYS[@]}"; do
    KEY_CHECK+=" && grep -q '^${k}' /root/hwreport.txt"
  done
  remote_cmd "$h" "${KEY_CHECK}" \
    && pass "${h}: /root/hwreport.txt contains all required keys (${HWREPORT_KEYS[*]})" \
    || fail "${h}: /root/hwreport.txt missing or incomplete (expected: ${HWREPORT_KEYS[*]})"
done

# ------------------------------------------------------------------------------
# Q13: Replace /etc/issue Content (12.html - issue.yml)
# ------------------------------------------------------------------------------
section "Q13: Replace /etc/issue Content (issue.yml)"
[[ -f "${ANSIBLE_DIR}/issue.yml" ]] && pass "issue.yml exists" || fail "issue.yml missing"
for h in "${DEV_HOSTS[@]}"; do
  remote_cmd "$h" "grep -q 'Development' /etc/issue" && pass "${h}: /etc/issue contains 'Development'" || fail "${h}: /etc/issue missing 'Development'"
done
for h in "${TEST_HOSTS[@]}"; do
  remote_cmd "$h" "grep -q 'Test' /etc/issue" && pass "${h}: /etc/issue contains 'Test'" || fail "${h}: /etc/issue missing 'Test'"
done
for h in "${PROD_HOSTS[@]}"; do
  remote_cmd "$h" "grep -q 'Production' /etc/issue" && pass "${h}: /etc/issue contains 'Production'" || fail "${h}: /etc/issue missing 'Production'"
done

# ------------------------------------------------------------------------------
# Q14: Node Information (13.html - host.j2 & hosts.yml)
# ------------------------------------------------------------------------------
section "Q14: Node Information (host.j2 & /etc/myhosts)"
[[ -f "${ANSIBLE_DIR}/host.j2" ]] && pass "host.j2 exists" || fail "host.j2 missing"
for h in "${DEV_HOSTS[@]}"; do
  if remote_cmd "$h" "test -f /etc/myhosts && grep -q 'node1.lab.example.com' /etc/myhosts && grep -q 'node2.lab.example.com' /etc/myhosts && grep -q 'node3.lab.example.com' /etc/myhosts && grep -q 'node4.lab.example.com' /etc/myhosts && grep -q 'node5.lab.example.com' /etc/myhosts"; then
    pass "${h}: /etc/myhosts contains all 5 managed nodes"
  else
    fail "${h}: /etc/myhosts missing or incomplete"
  fi
done

# ------------------------------------------------------------------------------
# Q15: Rekey Ansible Vault File (14.html - solaris.yml)
# ------------------------------------------------------------------------------
section "Q15: Rekey Ansible Vault File (solaris.yml)"
if [[ -f "${ANSIBLE_DIR}/solaris.yml" ]]; then
  head -n1 "${ANSIBLE_DIR}/solaris.yml" | grep -q "^\$ANSIBLE_VAULT" \
    && pass "solaris.yml is encrypted" \
    || fail "solaris.yml is not encrypted"
  TMP_PASS=$(mktemp)
  echo "redhat" > "$TMP_PASS"
  if ansible-vault view --vault-password-file="$TMP_PASS" "${ANSIBLE_DIR}/solaris.yml" >/dev/null 2>&1; then
    pass "solaris.yml successfully decrypts with new password 'redhat'"
  else
    fail "solaris.yml failed decryption with new password 'redhat'"
  fi
  rm -f "$TMP_PASS"
else
  fail "solaris.yml missing"
fi

# ------------------------------------------------------------------------------
# Q16: Crontab (15.html - crontab.yml)
# ------------------------------------------------------------------------------
section "Q16: Crontab (crontab.yml)"
[[ -f "${ANSIBLE_DIR}/crontab.yml" ]] && pass "crontab.yml exists" || fail "crontab.yml missing"
for h in "${ALL_NODES[@]}"; do
  remote_cmd "$h" "crontab -u student -l 2>/dev/null | grep -q 'EX294 in progress'" \
    && pass "${h}: student crontab contains 'EX294 in progress'" \
    || fail "${h}: student crontab missing 'EX294 in progress'"
done

# ------------------------------------------------------------------------------
# Q17: Creating LVM (16.html - lvm.yml)
# ------------------------------------------------------------------------------
section "Q17: Creating LVM (lvm.yml)"
[[ -f "${ANSIBLE_DIR}/lvm.yml" ]] && pass "lvm.yml exists" || fail "lvm.yml missing"
for h in "${ALL_NODES[@]}"; do
  if remote_cmd "$h" "lvs research/vectra >/dev/null 2>&1"; then
    SIZE_MB=$(remote_cmd "$h" "lvs --noheadings --units m -o lv_size research/vectra | tr -d ' mM' | cut -d. -f1" || echo "0")
    FS_TYPE=$(remote_cmd "$h" "blkid -s TYPE -o value /dev/research/vectra 2>/dev/null" || echo "none")
    if [[ "$FS_TYPE" == "ext4" ]]; then
      pass "${h}: LV research/vectra exists (${SIZE_MB}M, filesystem: ext4)"
    else
      fail "${h}: LV research/vectra exists (${SIZE_MB}M) but filesystem is '${FS_TYPE}' (expected ext4)"
    fi
  else
    fail "${h}: LV research/vectra not found (check if VG 'research' exists on ${h})"
  fi
done

# ------------------------------------------------------------------------------
# Summary Score
# ------------------------------------------------------------------------------
echo -e "\n${CYAN}==============================================================${RESET}"
PCT=0
if [[ $TOTAL_CHECKS -gt 0 ]]; then
  PCT=$(( PASS_COUNT * 100 / TOTAL_CHECKS ))
fi
echo -e "  MOCK EXAM    : ${MOCK^^}"
echo -e "  TOTAL CHECKS : ${TOTAL_CHECKS}"
echo -e "  PASSED       : ${GREEN}${PASS_COUNT}${RESET}"
echo -e "  FAILED       : ${RED}${FAIL_COUNT}${RESET}"
echo -e "  SCORE        : ${YELLOW}${PCT}%${RESET}"
echo -e "${CYAN}==============================================================${RESET}"
