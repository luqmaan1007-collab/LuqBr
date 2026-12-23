package main

import (
	"encoding/json"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"sort"
	"strings"
)

type packageManifest struct {
	Name string `json:"name"`
	Version string `json:"version"`
	Dependencies map[string]string `json:"dependencies"`
}

func readPackageManifest(path string) (packageManifest, error) {
	data, err := os.ReadFile(path)
	if err != nil { return packageManifest{}, err }
	var manifest packageManifest
	if err := json.Unmarshal(data, &manifest); err != nil { return manifest, fmt.Errorf("invalid %s: %w", path, err) }
	if manifest.Dependencies == nil { manifest.Dependencies = map[string]string{} }
	return manifest, nil
}

func writePackageManifest(path string, manifest packageManifest) error {
	data, err := json.MarshalIndent(manifest, "", "  ")
	if err != nil { return err }
	return os.WriteFile(path, append(data, '\n'), 0644)
}

func validPackageName(name string) bool {
	if name == "" || name == "." || name == ".." || strings.ContainsAny(name, string([]byte{47, 92})) { return false }
	if !((name[0]>='A'&&name[0]<='Z')||(name[0]>='a'&&name[0]<='z')||name[0]=='_') { return false }
	for i:=1;i<len(name);i++ {
		ch:=name[i]
		if !((ch>='A'&&ch<='Z')||(ch>='a'&&ch<='z')||(ch>='0'&&ch<='9')||ch=='_'||ch=='-') { return false }
	}
	return true
}

func copyPackageTree(src, dst string) error {
	return filepath.WalkDir(src, func(path string, entry os.DirEntry, walkErr error) error {
		if walkErr != nil { return walkErr }
		rel, err := filepath.Rel(src, path); if err != nil { return err }
		if rel == "." { return os.MkdirAll(dst, 0755) }
		if entry.Type()&os.ModeSymlink != 0 { return fmt.Errorf("package contains a symlink: %s", rel) }
		target := filepath.Join(dst, rel)
		if entry.IsDir() { return os.MkdirAll(target, 0755) }
		info, err := entry.Info(); if err != nil { return err }
		if !info.Mode().IsRegular() { return fmt.Errorf("package contains a non-regular file: %s", rel) }
		if err := os.MkdirAll(filepath.Dir(target), 0755); err != nil { return err }
		in, err := os.Open(path); if err != nil { return err }
		out, err := os.OpenFile(target, os.O_CREATE|os.O_TRUNC|os.O_WRONLY, 0644); if err != nil { in.Close(); return err }
		_, copyErr := io.Copy(out, in); in.Close(); closeErr := out.Close()
		if copyErr != nil { return copyErr }; return closeErr
	})
}

func packageCommand(args []string) error {
	if len(args) == 0 { return fmt.Errorf("usage: engcode pkg init [name] | add <folder> | install | list") }
	cwd, err := os.Getwd(); if err != nil { return err }
	manifestPath := filepath.Join(cwd, "engcode.json")
	switch args[0] {
	case "init":
		if len(args) > 2 { return fmt.Errorf("usage: engcode pkg init [name]") }
		name := filepath.Base(cwd); if len(args) == 2 { name = args[1] }
		if !validPackageName(name) { return fmt.Errorf("invalid project name %q", name) }
		if _, err := os.Stat(manifestPath); err == nil { return fmt.Errorf("engcode.json already exists") } else if !os.IsNotExist(err) { return err }
		m := packageManifest{Name:name, Version:"0.1.0", Dependencies:map[string]string{}}
		if err := writePackageManifest(manifestPath,m); err != nil { return err }
		fmt.Println("Initialized ENGCODE project:", name)
		return nil
	case "add":
		if len(args) != 2 { return fmt.Errorf("usage: engcode pkg add <package-folder>") }
		m, err := readPackageManifest(manifestPath); if err != nil { return fmt.Errorf("run 'engcode pkg init' first: %w",err) }
		src, err := filepath.Abs(args[1]); if err != nil { return err }
		info, err := os.Stat(src); if err != nil { return err }; if !info.IsDir() { return fmt.Errorf("package source must be a directory") }
		name := filepath.Base(filepath.Clean(src)); if !validPackageName(name) { return fmt.Errorf("invalid package folder name %q",name) }
		if _, err := os.Stat(filepath.Join(src,"package.eng")); err != nil { return fmt.Errorf("package must contain package.eng: %w",err) }
		dst := filepath.Join(cwd,".engcode","packages",name)
		if err := os.RemoveAll(dst); err != nil { return err }
		if err := copyPackageTree(src,dst); err != nil { return err }
		m.Dependencies[name] = "local"
		if err := writePackageManifest(manifestPath,m); err != nil { return err }
		fmt.Println("Added ENGCODE package:",name)
		return nil
	case "install":
		m, err := readPackageManifest(manifestPath); if err != nil { return fmt.Errorf("engcode.json not found: %w",err) }
		names:=make([]string,0,len(m.Dependencies)); for name:=range m.Dependencies { names=append(names,name) }; sort.Strings(names)
		for _,name:=range names {
			if !validPackageName(name) { return fmt.Errorf("invalid dependency name %q",name) }
			file:=filepath.Join(cwd,".engcode","packages",name,"package.eng")
			if _,err:=os.Stat(file);err!=nil { return fmt.Errorf("dependency %q is not vendored; add its package folder with 'engcode pkg add'",name) }
		}
		fmt.Printf("Verified %d vendored ENGCODE package(s). No network or npm required.\n",len(names))
		return nil
	case "list":
		m, err := readPackageManifest(manifestPath); if err != nil { return fmt.Errorf("engcode.json not found: %w",err) }
		names:=make([]string,0,len(m.Dependencies)); for name:=range m.Dependencies { names=append(names,name) }; sort.Strings(names)
		fmt.Printf("%s %s\n",m.Name,m.Version)
		for _,name:=range names { fmt.Printf("%s %s\n",name,m.Dependencies[name]) }
		return nil
	default: return fmt.Errorf("unknown pkg command %q",args[0])
	}
}

func projectRootFor(path string) (string,error) {
	dir,err:=filepath.Abs(filepath.Dir(path)); if err!=nil{return "",err}
	for {
		if _,err:=os.Stat(filepath.Join(dir,"engcode.json"));err==nil{return dir,nil}
		parent:=filepath.Dir(dir);if parent==dir{break};dir=parent
	}
	return "",fmt.Errorf("no engcode.json found; run 'engcode pkg init' in the project root")
}
