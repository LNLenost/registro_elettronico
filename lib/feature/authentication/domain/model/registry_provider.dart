enum RegistryProvider {
  classeViva,
  didUp,
  axios,
  classeVivaDocente,
  argoScuolaNext,
  nuvola,
  mastercom,
}

extension RegistryProviderValue on RegistryProvider {
  String get storageValue {
    switch (this) {
      case RegistryProvider.classeViva:
        return 'classeviva';
      case RegistryProvider.didUp:
        return 'didup';
      case RegistryProvider.axios:
        return 'axios';
      case RegistryProvider.classeVivaDocente:
        return 'classeviva_docente';
      case RegistryProvider.argoScuolaNext:
        return 'argoscuolanext';
      case RegistryProvider.nuvola:
        return 'nuvola';
      case RegistryProvider.mastercom:
        return 'mastercom';
    }
  }

  String get label {
    switch (this) {
      case RegistryProvider.classeViva:
        return 'ClasseViva';
      case RegistryProvider.didUp:
        return 'didUP';
      case RegistryProvider.axios:
        return 'Axios Italia';
      case RegistryProvider.classeVivaDocente:
        return 'ClasseViva (SPID/CIE)';
      case RegistryProvider.argoScuolaNext:
        return 'Argo ScuolaNext';
      case RegistryProvider.nuvola:
        return 'Nuvola (SissiWeb)';
      case RegistryProvider.mastercom:
        return 'Mastercom';
    }
  }

}

RegistryProvider? registryProviderFromStorage(String? value) {
  switch (value) {
    case 'classeviva':
      return RegistryProvider.classeViva;
    case 'didup':
      return RegistryProvider.didUp;
    case 'axios':
      return RegistryProvider.axios;
    case 'classeviva_docente':
      return RegistryProvider.classeVivaDocente;
    case 'argoscuolanext':
      return RegistryProvider.argoScuolaNext;
    case 'nuvola':
      return RegistryProvider.nuvola;
    case 'mastercom':
      return RegistryProvider.mastercom;
    default:
      return null;
  }
}
