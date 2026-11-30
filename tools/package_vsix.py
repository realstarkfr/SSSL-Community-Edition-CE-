"""Create a local, dependency-free VSIX from the checked-in extension tree."""
from pathlib import Path
import json, zipfile, xml.etree.ElementTree as ET
root=Path(__file__).resolve().parents[1]; ext=root/'vscode'
p=json.loads((ext/'package.json').read_text())
assert (ext/'src/sssl.lua').read_bytes()==(root/'src/sssl.lua').read_bytes()
assert (ext/'tools/sssl_cli.lua').read_bytes()==(root/'tools/sssl_cli.lua').read_bytes()
ns='http://schemas.microsoft.com/developer/vsx-schema/2011'; ET.register_namespace('',ns)
def tag(parent,name,text=None,**attrs):
    x=ET.SubElement(parent,'{'+ns+'}'+name,attrs); x.text=text; return x
m=ET.Element('{'+ns+'}PackageManifest',{'Version':'2.0.0'}); meta=tag(m,'Metadata')
tag(meta,'Identity',Id=p['name'],Version=p['version'],Publisher=p['publisher'],Language='en-US')
tag(meta,'DisplayName',p['displayName']);tag(meta,'Description',p['description']);tag(meta,'Tags','sssl,language,balatro,dataverse');tag(meta,'Categories',','.join(p['categories']))
props=tag(meta,'Properties')
for k,v in [('Microsoft.VisualStudio.Code.Engine',p['engines']['vscode']),('Microsoft.VisualStudio.Code.ExtensionDependencies',''),('Microsoft.VisualStudio.Code.ExtensionPack',''),('Microsoft.VisualStudio.Code.ExecutesCode','true')]:tag(props,'Property',Id=k,Value=v)
tag(meta,'Icon','extension/'+p['icon']);inst=tag(m,'Installation');tag(inst,'InstallationTarget',Id='Microsoft.VisualStudio.Code');tag(m,'Dependencies');assets=tag(m,'Assets')
for typ,rel in [('Microsoft.VisualStudio.Code.Manifest','package.json'),('Microsoft.VisualStudio.Services.Content.Details','README.md'),('Microsoft.VisualStudio.Services.Icons.Default',p['icon'])]:tag(assets,'Asset',Type=typ,Path='extension/'+rel,Addressable='true')
ctns='http://schemas.openxmlformats.org/package/2006/content-types';ET.register_namespace('ct',ctns);ct=ET.Element('{'+ctns+'}Types')
for suffix,mime in [('json','application/json'),('js','application/javascript'),('lua','text/plain'),('md','text/markdown'),('txt','text/plain'),('png','image/png'),('vsixmanifest','text/xml')]:ET.SubElement(ct,'{'+ctns+'}Default',Extension=suffix,ContentType=mime)
output=root/f'SSSL_Language_Support-{p["version"]}.vsix'
with zipfile.ZipFile(output,'w',zipfile.ZIP_DEFLATED) as z:
    z.writestr('extension.vsixmanifest',ET.tostring(m,encoding='utf-8',xml_declaration=True))
    z.writestr('[Content_Types].xml',ET.tostring(ct,encoding='utf-8',xml_declaration=True))
    for rel in ['ASSET-NOTICE.md', 'LICENSE.txt', 'README.md', 'bridge.js', 'extension.js', 'icons/extension.png', 'icons/sssl.png', 'language-configuration.json', 'language-data.json', 'package.json', 'snippets/sssl.json', 'src/sssl.lua', 'syntaxes/sssl.tmLanguage.json', 'tools/sssl_cli.lua']:
        f=ext/rel
        assert f.is_file() and not f.is_symlink() and f.resolve().is_relative_to(ext)
        z.write(f,'extension/'+rel)
with zipfile.ZipFile(output) as z:
    assert z.testzip() is None
    names=set(z.namelist());manifest=ET.fromstring(z.read('extension.vsixmanifest'))
    for a in manifest.findall('.//{'+ns+'}Asset'):assert a.attrib['Path'] in names
    pkg=json.loads(z.read('extension/package.json'));assert pkg==p
    for path in [p['icon'],p['main'],p['contributes']['languages'][0]['configuration'],*p['contributes']['languages'][0]['icon'].values(),*[x['path'] for x in p['contributes']['grammars']+p['contributes']['snippets']]]:assert 'extension/'+path.removeprefix('./') in names
    assert z.read('extension/src/sssl.lua')==(root/'src/sssl.lua').read_bytes()
print(f'PASS VSIX structure: {len(names)} files, {output.stat().st_size:,} bytes; actual VS Code install not tested')
