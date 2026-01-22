# bulk renamer
bulk rename files with powershell and python.

python version coming soon.

## how to use
the command:  
```powershell
.\renamer.ps1 -Directory "C:\folder\my-personal-stuff" -StartNumber 4 -EndNumber 11 -Filter "*.png"
```

simplified version:  
```powershell
.\renamer.ps1 "C:\folder\my-personal-stuff" 4 11 "*.png"
```

preview version, when you want to preview the command before executing it:  
```powershell
.\renamer.ps1 -Directory "C:\folder\my-personal-stuff" -StartNumber 4 -EndNumber 11 -Filter "*.png" -WhatIf
```
<br>
you can also use it normally (without entering the arguments) by running the script
