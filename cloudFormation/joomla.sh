#!/usr/bin/env bash
# cda04_joomla_setup.sh — Fully automated Joomla setup on Ubuntu (LAMP + Apache)

set -euo pipefail
IFS=$'\n\t'

#### VARIABLES – Customize These Before Running ####
# MySQL/RDS Database Settings (used during Joomla installation via web wizard)
RDS_ENDPOINT="joomladb.ccx0q8ckeoeq.us-east-1.rds.amazonaws.com"
DB_NAME="joomla_db"
DB_USER="joomla_user"
DB_PASS="joomla123password"

# Joomla Download URL (update as needed)
JOOMLA_ZIP_URL="https://github.com/joomla/joomla-cms/releases/download/3.9.28/Joomla_3.9.28-Stable-Full_Package.zip"

# Document root (modify if Joomla should reside in a subfolder)
DOC_ROOT="/var/www/html"

#### SCRIPT START ####

echo "1. Updating package lists..."
sudo apt update -y

echo "2. Installing Apache, PHP & required modules..."
sudo apt install -y apache2 php libapache2-mod-php php-mysql php-xml php-gd unzip

echo "3. Starting and enabling Apache service..."
sudo systemctl start apache2
sudo systemctl enable apache2

echo "4. Navigating to document root..."
cd "$DOC_ROOT"

echo "5. Downloading Joomla package..."
sudo curl -L -o joomla.zip "$JOOMLA_ZIP_URL"

echo "6. Extracting Joomla package..."
sudo unzip -o joomla.zip
sudo rm joomla.zip

echo "7. Setting correct ownership & permissions..."
sudo chown -R www-data:www-data "$DOC_ROOT"
sudo chmod -R 755 "$DOC_ROOT"

if [ -f "$DOC_ROOT/index.html" ]; then
  echo "8. Removing default index.html..."
  sudo rm "$DOC_ROOT/index.html"
fi

echo "9. Ensuring index.php is prioritized in DirectoryIndex..."
APACHE_DIR_CONF="/etc/apache2/mods-enabled/dir.conf"
sudo sed -i 's/DirectoryIndex.*/DirectoryIndex index.php index.html index.cgi index.pl index.xhtml index.htm/' "$APACHE_DIR_CONF"

echo "10. Restarting Apache to apply config changes..."
sudo systemctl restart apache2

### Install AWS SSM Agent for management.

echo "Installing AWS SSM Agent..."

# Detect Ubuntu version
UBUNTU_VERSION=$(lsb_release -rs)
MAJOR=${UBUNTU_VERSION%%.*}

# Function for Snap-based installation (recommended for newer Ubuntu versions)
install_via_snap() {
  echo "Using Snap to install SSM Agent..."
  sudo snap install amazon-ssm-agent --classic
  echo "Enabling and starting SSM agent via Snap..."
  sudo systemctl enable snap.amazon-ssm-agent.amazon-ssm-agent.service
  sudo systemctl start snap.amazon-ssm-agent.amazon-ssm-agent.service
}

####  Function for deb installer (legacy support)
#install_via_deb() {
#  echo "Using .deb installer for SSM Agent..."
#  TMPDIR=$(mktemp -d)
#  pushd "$TMPDIR" >/dev/null
#
#  ARCH=$(dpkg --print-architecture)
#  if [[ "$ARCH" == "amd64" ]]; then
#    URL="https://s3.amazonaws.com/ec2-downloads-windows/SSMAgent/latest/debian_amd64/amazon-ssm-agent.deb"
#  elif [[ "$ARCH" == "arm64" ]]; then
#    URL="https://s3.amazonaws.com/ec2-downloads-windows/SSMAgent/latest/debian_arm64/amazon-ssm-agent.deb"
#  else
#    echo "Unsupported architecture: $ARCH"
#    exit 1
#  fi

#  echo "Downloading from: $URL"
#  wget -q "$URL" -O amazon-ssm-agent.deb
#  sudo dpkg -i amazon-ssm-agent.deb || sudo apt-get install -f -y
#  popd >/dev/null
#  rm -rf "$TMPDIR"
#
#  echo "Enabling and starting SSM Agent..."
#  sudo systemctl enable amazon-ssm-agent
#  sudo systemctl start amazon-ssm-agent
#}

### Choose installation method based on OS version
#if [ "$MAJOR" -ge 18 ]; then
#  install_via_snap
#else
#  install_via_deb
#fi

#echo "Verifying SSM Agent status..."
#if [ "$MAJOR" -ge 18 ]; then
#  sudo systemctl status snap.amazon-ssm-agent.amazon-ssm-agent.service --no-pager
#else
#  sudo systemctl status amazon-ssm-agent --no-pager
#fi

echo "SSM Agent installation complete."

### install MySQL
sudo apt update
sudo apt install -y mysql-server

### verify installation
sudo systemctl status mysql

### start and enable mysql
sudo systemctl start mysql
sudo systemctl enable mysql
mysql --version

### Create database and user
# Ensure script runs with root privileges
if [ "$(id -u)" -ne 0 ]; then
  echo "Please run as root or via sudo"
  exit 1
fi
echo "Creating MySQL database and user for Joomla..."

# MySQL commands passed via heredoc; executed as root via sudo
sudo mysql <<EOF
CREATE USER '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASS}';
GRANT ALL PRIVILEGES ON ${DB_NAME}.* TO '${DB_USER}'@'localhost';
FLUSH PRIVILEGES;
SHOW GRANTS FOR '${DB_USER}'@'localhost';
EOF

echo ""
echo "11. Joomla files are set up."
echo "Next steps:"
echo " - Open your browser and navigate to your server’s public IP or domain."
echo " - Use the Joomla web installer."
echo " - Enter DB details:"
echo "     Database Type: MySQLi"
echo "     Host: $RDS_ENDPOINT"
echo "     Username: $DB_USER"
echo "     Password: [*** hidden in script ***]"
echo "     Database Name: $DB_NAME"
echo " - (Optional) Install Sample Data."
echo "12. Once the web installer completes, remove the installation folder:"
echo "    sudo rm -rf $DOC_ROOT/installation"
echo ""
echo "Joomla setup is ready for completion via the web installer."

exit 0

# mysql -h 127.0.0.1 -P 3306 -u admin -p
# mysql -h 127.0.0.1 -P 3306 -u joomla_user -p
# SHOW GRANTS FOR 'joomla_user'@'localhost'