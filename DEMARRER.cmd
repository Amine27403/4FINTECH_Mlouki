@echo off
cd /d "%~dp0"
vagrant up
vagrant ssh -c "bash /vagrant/scripts/demarrer.sh"
pause
