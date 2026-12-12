func digits(part string) bool => !empty(part) && reduce(range(0,length(part)),true,(ok,i) => ok && contains('0123456789',substring(part,i,1)))
func numericVersion(parts array) bool => length(parts) == 3 && reduce(parts,true,(ok,part) => ok && digits(part))
func galleryPath(parts array) bool => length(parts) == 13 && parts[?0] == '' && parts[?1] == 'subscriptions' && !empty(parts[?2]) && parts[?3] == 'resourcegroups' && !empty(parts[?4]) && parts[?5] == 'providers' && parts[?6] == 'microsoft.compute' && parts[?7] == 'galleries' && !empty(parts[?8]) && parts[?9] == 'images' && !empty(parts[?10]) && parts[?11] == 'versions'
@export()
func imageVersion(id string) string => galleryPath(split(toLower(id),'/')) && numericVersion(split(last(split(id, '/')), '.'))
  ? id
  : fail('Supply an immutable gallery image version for every role.')
