@echo off
cd /d "%~dp0"
vagrant up
vagrant ssh -c "bash /vagrant/scripts/start.sh; bash /vagrant/scripts/check.sh"
pause
